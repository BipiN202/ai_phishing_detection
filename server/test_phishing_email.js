const { analyzeEmail } = require('./phishing_scanner');
const fs = require('fs');

const emailText = `Invoice #78321 – Pending Payment Hello,

Please find attached the invoice for your recent transaction.
If payment has already been made, kindly ignore this email.

Download invoice:
http://onedrive-docs-support.com/invoice.pdf

Regards,
Accounts Department`;

async function main() {
  try {
    const result = await analyzeEmail({
      subject: 'Invoice #78321 \u2013 Pending Payment',
      text: emailText,
      html: emailText,
      sender: 'someone@example.com'
    });
    fs.writeFileSync('test_output.json', JSON.stringify(result, null, 2));
    console.log("Success");
  } catch (error) {
    fs.writeFileSync('test_error.txt', error.stack || error.toString());
    console.log("Error");
  }
}

main();
