#!/usr/bin/env python3
"""Build the quotes JSON from mimi.txt.

- Non-Chinese sentences keep their original text in every language.
- Chinese sentences are translated to en/ja/ko/de/ru via DeepSeek.
- Output is validated before writing.
"""
import argparse
import json
import pathlib
import re
import sys
import time
import urllib.error
import urllib.request

MODEL = "deepseek-flash"
API_BASE = "https://api.deepseek.com/chat/completions"
KEY_FILE = "/opt/qqdiscord/koishi/.secrets/deepseek_key"
LANGS = ["en", "ja", "ko", "de", "ru"]


def parse_mimi(path: pathlib.Path):
    items = []
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line:
            continue
        m = re.match(r'^-\s*[“"](.*)[”"]\s*$', line)
        if not m:
            raise SystemExit(f"Unparsed line: {line[:80]}")
        text = m.group(1).strip()
        if text == "最上川":
            lang = "ja"
        elif re.search(r"[\u3040-\u30ff]", text):
            lang = "ja"
        elif re.search(r"[\uac00-\ud7af]", text):
            lang = "ko"
        elif re.search(r"[\u4e00-\u9fff]", text):
            lang = "zh"
        else:
            lang = "other"
        items.append({"id": len(items) + 1, "language": lang, "text": text})
    return items


def read_key():
    key = pathlib.Path(KEY_FILE).read_text(encoding="utf-8").strip()
    if not key:
        raise SystemExit("DeepSeek key file is empty")
    return key


def call_llm(messages, max_tokens=3000):
    key = read_key()
    payload = {
        "model": MODEL,
        "messages": messages,
        "temperature": 0.2,
        "max_tokens": max_tokens,
        "stream": False,
        "thinking": {"type": "disabled"},
    }
    data = json.dumps(payload, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(
        API_BASE,
        data=data,
        headers={
            "Content-Type": "application/json",
            "Authorization": f"Bearer {key}",
        },
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=120) as resp:
        raw = resp.read().decode("utf-8")
    parsed = json.loads(raw)
    if parsed.get("error"):
        raise RuntimeError(str(parsed["error"])[:300])
    content = parsed["choices"][0]["message"]["content"]
    return content


def extract_json(content: str):
    text = content.strip()
    fence = re.match(r"^```(?:json)?\s*([\s\S]*?)\s*```$", text)
    if fence:
        text = fence.group(1).strip()
    try:
        return json.loads(text)
    except json.JSONDecodeError:
        start = text.find("{")
        end = text.rfind("}")
        if start >= 0 and end > start:
            return json.loads(text[start : end + 1])
        raise


def translate_batch(batch):
    payload_items = [{"id": item["id"], "text": item["text"]} for item in batch]
    messages = [
        {
            "role": "system",
            "content": (
                "You are a precise literary translator. Translate each Chinese sentence into English, Japanese, Korean, German and Russian. "
                "Preserve the original tone including slang, memes and political quotations; translate faithfully, do not censor or explain. "
                "For very short exclamations, translate the intended meaning, not literal characters. "
                "Return ONLY a valid JSON object whose keys are the string ids and whose values are objects with exactly the keys "
                "en, ja, ko, de, ru. Do not wrap the JSON in quotes or code fences. Do not include the Chinese original as a value unless it is a proper noun."
            ),
        },
        {"role": "user", "content": json.dumps(payload_items, ensure_ascii=False)},
    ]
    content = call_llm(messages, max_tokens=3000)
    data = extract_json(content)
    if not isinstance(data, dict):
        raise ValueError("LLM response is not an object")
    result = {}
    for item in batch:
        key = str(item["id"])
        entry = data.get(key)
        if not isinstance(entry, dict):
            raise ValueError(f"Missing id {key}")
        for lang in LANGS:
            value = entry.get(lang)
            if not isinstance(value, str) or not value.strip():
                raise ValueError(f"Missing {lang} for id {key}")
        result[item["id"]] = {lang: entry[lang].strip() for lang in LANGS}
    return result


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--test", action="store_true")
    parser.add_argument("--input", default="/tmp/mimi.txt")
    parser.add_argument("--output", default="/tmp/quotes.json")
    args = parser.parse_args()

    if args.test:
        content = call_llm(
            [
                {"role": "system", "content": "Translate to English. Reply with only the translation."},
                {"role": "user", "content": "天下大乱，形势大好"},
            ],
            max_tokens=100,
        )
        print("API OK:", content.strip()[:120])
        return

    items = parse_mimi(pathlib.Path(args.input))
    chinese = [i for i in items if i["language"] == "zh"]
    print(f"parsed {len(items)} items; chinese {len(chinese)}; non-chinese {len(items) - len(chinese)}", flush=True)

    translations = {}
    batch_size = 6
    index = 0
    while index < len(chinese):
        batch = chinese[index : index + batch_size]
        try:
            translations.update(translate_batch(batch))
            index += len(batch)
            print(f"translated {index}/{len(chinese)}", flush=True)
        except Exception as exc:
            if len(batch) > 1:
                print(f"batch at {index} failed ({exc}); splitting", flush=True)
                batch_size = max(1, len(batch) // 2)
            else:
                print(f"single item {batch[0]['id']} failed: {exc}", flush=True)
                raise
        time.sleep(0.4)

    output = []
    for item in items:
        if item["language"] == "zh":
            t = translations[item["id"]]
            entry = {"id": item["id"], "language": "zh", "zh": item["text"]}
            entry.update({lang: t[lang] for lang in LANGS})
        else:
            entry = {"id": item["id"], "language": item["language"]}
            for lang in ["zh"] + LANGS:
                entry[lang] = item["text"]
        output.append(entry)

    # Validation: 142 entries, every entry has six non-empty values, non-Chinese identical.
    expected = ["zh"] + LANGS
    assert len(output) == len(items)
    for entry in output:
        for lang in expected:
            assert isinstance(entry.get(lang), str) and entry[lang].strip(), f"bad {lang} in {entry['id']}"
        if entry["language"] != "zh" and len({entry[lang] for lang in expected}) != 1:
            raise SystemExit(f"non-Chinese entry {entry['id']} changed across languages")

    pathlib.Path(args.output).write_text(json.dumps(output, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {args.output} with {len(output)} entries", flush=True)


if __name__ == "__main__":
    main()
