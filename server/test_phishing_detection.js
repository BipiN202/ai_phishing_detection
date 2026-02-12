// Test phishing detection with known phishing examples
const { analyzeEmailForWebhook } = require('./phishing_scanner');

const testCases = [
  {
    name: 'PayPal Typosquatting',
    email: {
      from: 'security@paypaI.com',
      subject: 'Immediate Action Required – Account Suspension',
      text: `Dear User,

We detected unusual activity in your account.
Please verify your account immediately to avoid suspension.

Verify here:
http://secure-login-paypaI.com/verify

Failure to act within 2 hours will result in permanent account closure.

Security Team`,
      html: ''
    },
    expectedClassification: 'PHISHING',
    expectedMinScore: 60
  },
  {
    name: 'OneDrive Fake Invoice',
    email: {
      from: 'accounts@company.com',
      subject: 'Invoice #78321 – Pending Payment',
      text: `Hello,

Please find attached the invoice for your recent transaction.
If payment has already been made, kindly ignore this email.

Download invoice:
http://onedrive-docs-support.com/invoice.pdf

Regards,
Accounts Department`,
      html: ''
    },
    expectedClassification: 'PHISHING',
    expectedMinScore: 50
  },
  {
    name: 'Legitimate Email',
    email: {
      from: 'newsletter@company.com',
      subject: 'Monthly Newsletter - February 2026',
      text: `Hi there,

Here's our monthly newsletter with updates and tips.

Read more: https://company.com/newsletter

Best regards,
Marketing Team`,
      html: ''
    },
    expectedClassification: 'SAFE',
    expectedMaxScore: 40
  }
];

async function runTests() {
  console.log('🧪 Running Phishing Detection Tests\n');
  
  let passed = 0;
  let failed = 0;
  
  for (const test of testCases) {
    console.log(`\n📧 Test: ${test.name}`);
    console.log(`   From: ${test.email.from}`);
    console.log(`   Subject: ${test.email.subject}`);
    
    try {
      const result = await analyzeEmailForWebhook(test.email);
      
      console.log(`   Result: ${result.classification} (score: ${result.risk_score})`);
      console.log(`   Explanation: ${result.explanation}`);
      
      if (result.typosquatting && result.typosquatting.length > 0) {
        console.log(`   ⚠️  Typosquatting: ${result.typosquatting[0].reason}`);
      }
      
      if (result.impersonations && result.impersonations.length > 0) {
        console.log(`   ⚠️  Impersonation: ${result.impersonations[0].reason}`);
      }
      
      // Check if result matches expectations
      const classificationMatch = result.classification === test.expectedClassification;
      const scoreMatch = test.expectedClassification === 'PHISHING' 
        ? result.risk_score >= test.expectedMinScore
        : result.risk_score <= test.expectedMaxScore;
      
      if (classificationMatch && scoreMatch) {
        console.log(`   ✅ PASSED`);
        passed++;
      } else {
        console.log(`   ❌ FAILED`);
        console.log(`      Expected: ${test.expectedClassification} with score ${test.expectedClassification === 'PHISHING' ? '>=' + test.expectedMinScore : '<=' + test.expectedMaxScore}`);
        console.log(`      Got: ${result.classification} with score ${result.risk_score}`);
        failed++;
      }
    } catch (error) {
      console.log(`   ❌ ERROR: ${error.message}`);
      failed++;
    }
  }
  
  console.log(`\n\n📊 Test Results:`);
  console.log(`   ✅ Passed: ${passed}/${testCases.length}`);
  console.log(`   ❌ Failed: ${failed}/${testCases.length}`);
  
  if (failed === 0) {
    console.log(`\n🎉 All tests passed!`);
  } else {
    console.log(`\n⚠️  Some tests failed. Review the detection logic.`);
  }
}

// Run tests
runTests().catch(console.error);
