const { analyzeEmail } = require('./phishing_scanner');

const emailText = `Dear Customer,

We detected unusual activity on your bank account.
Your account has been temporarily suspended for security reasons.

To restore access immediately, please verify your account information using the secure link below:

http://bank-verification-secure-login.com/verify

Failure to verify within 24 hours will result in permanent account suspension.

Thank you,
Security Team`;

async function main() {
  const result = await analyzeEmail({
    subject: 'Security Alert',
    text: emailText,
    html: emailText,
    sender: 'security@bank-alert-support.com'
  });
  console.log(JSON.stringify(result, null, 2));
}

main().catch(console.error);
