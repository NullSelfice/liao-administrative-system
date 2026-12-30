using System.Net;

namespace LiaoAdmin.Api.Controllers;

public static class HtmlPages
{
    private const string SharedCss = """
        :root { color-scheme: light dark; }
        * { box-sizing: border-box; }
        html, body { margin: 0; padding: 0; min-height: 100%; }
        body {
          font-family: "Segoe UI", "Inter", "PingFang SC", "Microsoft YaHei", sans-serif;
          background: #0b0d10;
          color: #f4f4f1;
          display: flex; align-items: center; justify-content: center;
          padding: 24px;
          background-image: radial-gradient(circle at 20% 10%, rgba(255,255,255,.11), transparent 35%),
                            radial-gradient(circle at 85% 85%, rgba(120,160,255,.18), transparent 40%);
        }
        .card {
          width: min(520px, 100%);
          padding: 40px 36px;
          background: rgba(255,255,255,.08);
          border: 1px solid rgba(255,255,255,.22);
          backdrop-filter: blur(22px);
          -webkit-backdrop-filter: blur(22px);
        }
        .brand { font-size: 12px; letter-spacing: .22em; text-transform: uppercase; opacity: .72; margin-bottom: 22px; }
        h1 { font-size: 34px; line-height: 1.1; font-weight: 700; letter-spacing: -.02em; margin: 0 0 14px; }
        p { font-size: 15px; line-height: 1.6; opacity: .86; margin: 0 0 10px; }
        .mark { width: 46px; height: 46px; display: flex; align-items: center; justify-content: center; font-weight: 800; font-size: 20px; margin-bottom: 22px; background: #f4f4f1; color: #0b0d10; }
        .err { color: #ff9c9c; }
        .ok { color: #9df2b0; }
        .qr { background: #fff; padding: 18px; display: flex; align-items: center; justify-content: center; min-height: 260px; margin: 24px 0; }
        .qr img { display: block; width: 100%; max-width: 300px; height: auto; image-rendering: pixelated; }
        .qr .placeholder { color: #111; font-size: 14px; text-align: center; }
        .hint { font-size: 13px; opacity: .68; }
        .foot { margin-top: 28px; padding-top: 16px; border-top: 1px solid rgba(255,255,255,.16); font-size: 12px; opacity: .55; letter-spacing: .06em; }
        code { font-family: ui-monospace, Consolas, monospace; }
        """;

    public static string CallbackPage(string status, string? errorCode, string? errorMessage, string? displayName)
    {
        var title = status switch
        {
            "authorized" => "登录成功",
            "denied" => "很抱歉，您暂无权限",
            _ => "登录失败"
        };
        var message = status switch
        {
            "authorized" => "Discord 授权已完成，请返回 Liao Administrative System 应用。",
            "denied" => "很抱歉，您暂无权限。该账号不在指定 Discord 群组中，或没有所需身份组。",
            _ => "Discord 登录未能完成，请返回应用重试。"
        };
        if (status == "authorized" && !string.IsNullOrWhiteSpace(displayName))
        {
            message = $"{WebUtility.HtmlEncode(displayName)}，Discord 授权已完成，请返回 Liao Administrative System 应用。";
        }
        var codeHtml = string.IsNullOrWhiteSpace(errorCode)
            ? ""
            : $"<p class=\"hint\">错误代码：<code>{WebUtility.HtmlEncode(errorCode)}</code></p>";
        var statusClass = status == "authorized" ? "ok" : "err";
        return $$"""
            <!doctype html>
            <html lang="zh-CN">
            <head>
              <meta charset="utf-8">
              <meta name="viewport" content="width=device-width, initial-scale=1">
              <title>{{WebUtility.HtmlEncode(title)}} · Liao Administrative System</title>
              <style>{{SharedCss}}</style>
            </head>
            <body>
              <main class="card">
                <div class="brand">Liao Administrative System</div>
                <div class="mark">LA</div>
                <h1 class="{{statusClass}}">{{WebUtility.HtmlEncode(title)}}</h1>
                <p>{{message}}</p>
                {{codeHtml}}
                <p class="foot">Discord OAuth · 管理员端</p>
              </main>
            </body>
            </html>
            """;
    }

    public static string QrPage(string ticket)
    {
        var encodedTicket = WebUtility.HtmlEncode(ticket);
        return $$"""
            <!doctype html>
            <html lang="zh-CN">
            <head>
              <meta charset="utf-8">
              <meta name="viewport" content="width=device-width, initial-scale=1">
              <title>QQ 扫码登录 · Liao Administrative System</title>
              <style>{{SharedCss}}</style>
            </head>
            <body>
              <main class="card">
                <div class="brand">Liao Administrative System</div>
                <div class="mark">QQ</div>
                <h1>QQ 扫码登录</h1>
                <p>请使用手机 QQ 扫描下方二维码登录 NapCat 的 Linux QQ 会话。</p>
                <div class="qr" id="qr-box"><div class="placeholder">正在获取二维码…</div></div>
                <p id="status" class="hint">正在等待二维码…</p>
                <p class="hint">此页面每 2 秒自动检查登录状态；二维码过期时会自动尝试刷新。</p>
                <p class="foot">NapCat / Linux QQ · 登录尝试</p>
              </main>
              <script>
                (function () {
                  const ticket = {{System.Text.Json.JsonSerializer.Serialize(ticket)}};
                  const box = document.getElementById('qr-box');
                  const status = document.getElementById('status');
                  let lastImg = '';
                  async function poll() {
                    try {
                      const res = await fetch('/las-api/qr/' + encodeURIComponent(ticket) + '/status', { cache: 'no-store' });
                      const data = await res.json();
                      if (!res.ok) {
                        status.textContent = (data && data.error && data.error.message) ? data.error.message : '二维码链接已失效，请回到应用重新获取。';
                        status.className = 'hint err';
                        return;
                      }
                      if (data.status === 'success') {
                        box.innerHTML = '<div class="placeholder" style="color:#0a7a2f;font-weight:700;font-size:18px;">QQ 登录成功</div>';
                        status.textContent = '登录成功，可以关闭此页面并返回应用。';
                        status.className = 'hint ok';
                        return;
                      }
                      if (data.imageDataUrl) {
                        if (data.imageDataUrl !== lastImg) {
                          lastImg = data.imageDataUrl;
                          box.innerHTML = '';
                          const img = document.createElement('img');
                          img.alt = 'QQ 登录二维码';
                          img.src = data.imageDataUrl;
                          box.appendChild(img);
                        }
                        status.textContent = '请扫码确认登录。';
                        status.className = 'hint';
                      } else if (data.status === 'error') {
                        const known = {
                          NAPCAT_LOGIN_STATE_STUCK: 'NapCat 登录状态异常（内核认为已登录但实际离线），二维码被拒绝生成。请重启 NapCat 或让其退出后重试。',
                          NAPCAT_UNAVAILABLE: '无法连接 NapCat WebUI，请稍后重试。',
                          NAPCAT_AUTH_BACKOFF: 'NapCat WebUI 登录限流冷却中，请稍后重试。',
                          NAPCAT_QR_REFRESH_FAILED: '二维码刷新失败，正在重试…',
                          NAPCAT_NOT_RUNNING: 'NapCat 服务未运行。'
                        };
                        status.textContent = known[data.message] || data.message || '二维码不可用，正在重试…';
                        status.className = 'hint err';
                      } else {
                        status.textContent = data.message || '正在等待二维码…';
                        status.className = 'hint';
                      }
                    } catch (e) {
                      status.textContent = '暂时无法连接服务器，正在重试…';
                      status.className = 'hint err';
                    }
                    setTimeout(poll, 2000);
                  }
                  poll();
                })();
              </script>
            </body>
            </html>
            """;
    }

    public static string SimpleMessagePage(string title, string message)
    {
        return $$"""
            <!doctype html>
            <html lang="zh-CN">
            <head>
              <meta charset="utf-8">
              <meta name="viewport" content="width=device-width, initial-scale=1">
              <title>{{WebUtility.HtmlEncode(title)}} · Liao Administrative System</title>
              <style>{{SharedCss}}</style>
            </head>
            <body>
              <main class="card">
                <div class="brand">Liao Administrative System</div>
                <div class="mark">LA</div>
                <h1 class="err">{{WebUtility.HtmlEncode(title)}}</h1>
                <p>{{WebUtility.HtmlEncode(message)}}</p>
                <p class="foot">管理员端</p>
              </main>
            </body>
            </html>
            """;
    }
}
