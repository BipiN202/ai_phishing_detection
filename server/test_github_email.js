// Test legitimate GitHub security email for false positive
const { analyzeEmailForWebhook } = require('./phishing_scanner');

const githubEmail = {
  from: 'noreply@github.com',
  subject: 'Your GitHub security alert',
  text: `Hi Bipin,

A new login was detected from a new device.
You can review this activity in your GitHub account.

https://github.com/settings/security

If this was you, no action is required.

Thanks,
GitHub Security`,
  html: ''
};

async function testGitHubEmail() {
  console.log('🧪 Testing Legitimate GitHub Security Email\n');
  console.log(`From: ${githubEmail.from}`);
  console.log(`Subject: ${githubEmail.subject}`);
  console.log(`URL: https://github.com/settings/security\n`);
  
  try {
    const result = await analyzeEmailForWebhook(githubEmail);
    
    console.log(`Result: ${result.classification} (score: ${result.risk_score})`);
    console.log(`Explanation: ${result.explanation}`);
    
    if (result.typosquatting && result.typosquatting.length > 0) {
      console.log(`⚠️  Typosquatting: ${result.typosquatting[0].reason}`);
    }
    
    if (result.impersonations && result.impersonations.length > 0) {
      console.log(`⚠️  Impersonation: ${result.impersonations[0].reason}`);
    }
    
    if (result.classification === 'SAFE') {
      console.log(`\n✅ CORRECT: Legitimate email properly classified as SAFE`);
    } else {
      console.log(`\n❌ FALSE POSITIVE: Legitimate email incorrectly flagged as ${result.classification}`);
      console.log(`   This needs to be fixed to avoid blocking legitimate emails.`);
    }
  } catch (error) {
    console.log(`❌ ERROR: ${error.message}`);
  }
}

testGitHubEmail().catch(console.error);
