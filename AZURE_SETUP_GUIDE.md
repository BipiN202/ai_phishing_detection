# Azure AD & Exchange Online Setup Guide

This guide walks you through setting up Azure AD authentication and Exchange Online integration for the AI Phishing Detector application.

## Prerequisites

- Azure account with admin access
- PowerShell 5.1 or later
- Tenant ID: `1cad9509-9540-4938-82af-387e63a5eccf`
- Application (Client) ID: `2a3567d1-1358-41de-8d2a-e2a49032d299`

## Step 1: Install Required PowerShell Modules

Open PowerShell as Administrator and run the following commands:

```powershell
# Install Exchange Online Management module
Install-Module -Name ExchangeOnlineManagement -AllowPrerelease

# Install Microsoft Graph module
Install-Module Microsoft.Graph -AllowPrerelease

# Install Azure AD module
Install-Module -Name AzureAD

# Import Azure AD Preview module
Import-Module AzureADPreview

# Install Exchange Online Management (if not already installed)
Install-Module ExchangeOnlineManagement
```

> **Note**: If prompted about installing from an untrusted repository, type `Y` to confirm.

## Step 2: Connect to Azure AD

Connect to your Azure AD tenant:

```powershell
# Connect to Azure AD with your Tenant ID
Connect-AzureAD -TenantId 1cad9509-9540-4938-82af-387e63a5eccf
```

You'll be prompted to sign in with your Azure credentials.

## Step 3: Connect to Exchange Online

Connect to Exchange Online for email management:

```powershell
# Connect to Exchange Online with your Organization ID (Tenant ID)
Connect-ExchangeOnline -Organization 1cad9509-9540-4938-82af-387e63a5eccf
```

Sign in when prompted.

## Step 4: Verify Service Principal

Check if the service principal for your app exists:

```powershell
# Search for your app's service principal
Get-AzureADServicePrincipal -SearchString "Ai_Phishing_Detector"
```

### If Service Principal Doesn't Exist

If the above command returns nothing, you may need to create a service principal. This is typically done automatically when you grant admin consent in the Azure portal, but you can also create it manually:

```powershell
# Create a new service principal (if needed)
# Replace with your Application ID
New-AzureADServicePrincipal -AppId "2a3567d1-1358-41de-8d2a-e2a49032d299"
```

## Step 5: Configure API Permissions

In the Azure Portal ([https://portal.azure.com](https://portal.azure.com)):

1. Navigate to **Azure Active Directory** → **App registrations**
2. Select **AI_Phishing_Detector**
3. Go to **API permissions**
4. Add the following permissions:

### Microsoft Graph Permissions
- `User.Read` (Delegated)
- `Mail.Read` (Delegated)
- `Mail.Send` (Delegated)
- `offline_access` (Delegated)

### Office 365 Exchange Online Permissions
- `EWS.AccessAsUser.All` (Delegated)
- `IMAP.AccessAsUser.All` (Delegated)

5. Click **Grant admin consent** for your organization

## Step 6: Create Client Secret

1. In your app registration, go to **Certificates & secrets**
2. Click **New client secret**
3. Add a description (e.g., "AI Phishing Detector Secret")
4. Choose expiration period
5. Click **Add**
6. **IMPORTANT**: Copy the secret value immediately - you won't be able to see it again!

## Step 7: Configure Redirect URIs

1. Go to **Authentication** in your app registration
2. Add the following redirect URIs:

### For Mobile/Desktop App
- `http://localhost` (for development)
- Custom URI scheme: `msauth.com.yourcompany.aiphishingdetector://auth`

### For Web (if needed)
- `http://localhost:3000/auth/callback`

3. Enable **Public client flows** if using mobile/desktop authentication

## Step 8: Update Environment Variables

Update your `.env` file with the Azure credentials:

```env
# Azure AD Configuration
AZURE_TENANT_ID=1cad9509-9540-4938-82af-387e63a5eccf
AZURE_CLIENT_ID=2a3567d1-1358-41de-8d2a-e2a49032d299
AZURE_CLIENT_SECRET=<your-client-secret-from-step-6>

# Outlook/Exchange Configuration
OUTLOOK_EMAIL=bipinkhanal77@gmail.com
```

## Step 9: Resend API Configuration

For email sending functionality, you're using Resend. Get your API key:

1. Go to [https://resend.com/api-keys](https://resend.com/api-keys)
2. Sign in or create an account
3. Create a new API key
4. Copy the key and add to `.env`:

```env
# Resend API Configuration
RESEND_API_KEY=re_your_api_key_here
```

## Testing the Setup

### Test Azure AD Connection

```powershell
# Verify you're connected
Get-AzureADTenantDetail

# List your app registration
Get-AzureADApplication -Filter "DisplayName eq 'AI_Phishing_Detector'"
```

### Test Exchange Online Connection

```powershell
# List mailboxes (if you have permissions)
Get-Mailbox

# Check your connection
Get-ConnectionInformation
```

### Test from Your App

1. Run your Flutter app
2. Try connecting to Outlook using the toggle switch
3. Enter your email and app password
4. Verify the connection succeeds

## Troubleshooting

### "Module not found" Error
Run PowerShell as Administrator and ensure modules are installed in the correct scope:
```powershell
Install-Module -Name AzureAD -Scope CurrentUser
```

### "Insufficient privileges" Error
- Ensure you have admin consent granted in Azure Portal
- Check that API permissions are properly configured
- Verify you're signed in with an admin account

### "Authentication failed" Error
- Verify your Tenant ID and Client ID are correct
- Ensure client secret hasn't expired
- Check redirect URIs match your app configuration

### Connection Timeout
- Check your network connection
- Verify firewall isn't blocking Azure endpoints
- Try disconnecting and reconnecting

## Disconnect When Done

When finished with your PowerShell session:

```powershell
# Disconnect from Azure AD
Disconnect-AzureAD

# Disconnect from Exchange Online
Disconnect-ExchangeOnline
```

## Security Best Practices

1. **Never commit secrets to Git** - Use `.env` files and add them to `.gitignore`
2. **Rotate secrets regularly** - Update client secrets every 6-12 months
3. **Use least privilege** - Only request permissions your app actually needs
4. **Monitor access** - Regularly review Azure AD sign-in logs
5. **Use app passwords** - For IMAP/SMTP, use app-specific passwords, not your main password

## Additional Resources

- [Azure AD App Registration Documentation](https://docs.microsoft.com/en-us/azure/active-directory/develop/quickstart-register-app)
- [Exchange Online PowerShell](https://docs.microsoft.com/en-us/powershell/exchange/exchange-online-powershell)
- [Microsoft Graph API](https://docs.microsoft.com/en-us/graph/overview)
- [Resend Documentation](https://resend.com/docs)

## Quick Reference

| Item | Value |
|------|-------|
| Tenant ID | `1cad9509-9540-4938-82af-387e63a5eccf` |
| Application ID | `2a3567d1-1358-41de-8d2a-e2a49032d299` |
| Azure Portal | https://portal.azure.com |
| App Registrations | Azure AD → App registrations → AI_Phishing_Detector |
| Resend Dashboard | https://resend.com/api-keys |

---

**Last Updated**: January 30, 2026  
**Maintained By**: AI Phishing Detector Team
