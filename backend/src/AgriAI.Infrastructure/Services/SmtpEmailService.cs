using AgriAI.Application.Interfaces;
using MailKit;
using MailKit.Net.Smtp;
using MailKit.Security;
using Microsoft.Extensions.Configuration;
using MimeKit;

namespace AgriAI.Infrastructure.Services;

public class SmtpEmailService : IEmailService
{
    private readonly IConfiguration _configuration;

    public SmtpEmailService(IConfiguration configuration)
    {
        _configuration = configuration;
    }

    public async Task SendPasswordResetEmailAsync(
        string recipientEmail,
        string resetToken)
    {
        var host = _configuration["Email:SmtpHost"];
        var portValue = _configuration["Email:SmtpPort"];
        var username = _configuration["Email:Username"];
        var password = _configuration["Email:Password"];
        var senderEmail = _configuration["Email:SenderEmail"];
        var senderName = _configuration["Email:SenderName"] ?? "AgriAI";

        if (string.IsNullOrWhiteSpace(host) ||
            string.IsNullOrWhiteSpace(username) ||
            string.IsNullOrWhiteSpace(password) ||
            string.IsNullOrWhiteSpace(senderEmail))
        {
            throw new InvalidOperationException(
                "Email SMTP configuration is incomplete.");
        }

        var port = int.TryParse(portValue, out var parsedPort)
            ? parsedPort
            : 587;

        var security = _configuration["Email:Security"] ?? "StartTls";

        var socketOptions = security switch
        {
            "StartTls" => SecureSocketOptions.StartTls,
            "SslOnConnect" => SecureSocketOptions.SslOnConnect,
            "StartTlsWhenAvailable" => SecureSocketOptions.StartTlsWhenAvailable,
            _ => throw new InvalidOperationException(
                "Invalid SMTP security option.")
        };

        var message = new MimeMessage();

        message.From.Add(new MailboxAddress(senderName, senderEmail));
        message.To.Add(MailboxAddress.Parse(recipientEmail));
        message.Subject = "AgriAI - Password Reset";

        message.Body = new TextPart("plain")
        {
            Text = $"""
                Hello,

                We received a request to reset your AgriAI password.

                Your reset token is:

                {resetToken}

                This token expires in 15 minutes and can only be used once.

                If you didn't request this, please ignore this email.
                """
        };

        using var client = new SmtpClient();

        await client.ConnectAsync(host, port, socketOptions);
        await client.AuthenticateAsync(username, password);
        await client.SendAsync(message);
        await client.DisconnectAsync(true);
    }
}