namespace LiaoAdmin.Api.Infrastructure;

public sealed class ApiException : Exception
{
    public int StatusCode { get; }
    public string Code { get; }
    public object? Details { get; }

    public ApiException(int statusCode, string code, string message, object? details = null) : base(message)
    {
        StatusCode = statusCode;
        Code = code;
        Details = details;
    }
}

public sealed record ApiErrorBody(string Code, string Message, object? Details, string TraceId);

public sealed record ApiErrorEnvelope(ApiErrorBody Error);
