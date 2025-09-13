import 'dart:convert';
import 'package:http/http.dart' as http;

class EmailService {
  static const String _resendApiKey = 're_dbdhx3hg_NXW6qVs43xMtTfuLmoRvG1pY';
  static const String _fromEmail = 'no-reply@clipgenai.site';
  static const String _resendApiUrl = 'https://api.resend.com/emails';

  /// Sends video generation completion email
  static Future<bool> sendVideoGenerationCompletedEmail({
    required String email,
    required String userName,
    required int shortsCount,
    required String jobId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(_resendApiUrl),
        headers: {
          'Authorization': 'Bearer $_resendApiKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'from': 'ClipGen AI <$_fromEmail>',
          'to': [email],
          'subject': '🎬 Your AI Video Shorts Are Ready!',
          'html': _buildVideoGenerationCompletedHtml(
            userName: userName,
            shortsCount: shortsCount,
            jobId: jobId,
          ),
        }),
      );

      if (response.statusCode == 200) {
        print('Video generation completed email sent successfully to: $email');
        return true;
      } else {
        print('Error sending video generation email: ${response.statusCode} - ${response.body}');
        return false;
      }
    } catch (e) {
      print('Error sending video generation completed email: $e');
      return false;
    }
  }

  /// Sends subscription confirmation email
  static Future<bool> sendSubscriptionConfirmationEmail({
    required String email,
    required String userName,
    required String planName,
    required String planKey,
    required Map<String, dynamic> subscriptionData,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(_resendApiUrl),
        headers: {
          'Authorization': 'Bearer $_resendApiKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'from': 'ClipGen AI <$_fromEmail>',
          'to': [email],
          'subject': '🎉 Your $planName subscription is active!',
          'html': _buildSubscriptionConfirmationHtml(
            userName: userName,
            planName: planName,
            planKey: planKey,
            subscriptionData: subscriptionData,
          ),
        }),
      );

      if (response.statusCode == 200) {
        print('Subscription confirmation email sent successfully to: $email');
        return true;
      } else {
        print('Error sending subscription email: ${response.statusCode} - ${response.body}');
        return false;
      }
    } catch (e) {
      print('Error sending subscription confirmation email: $e');
      return false;
    }
  }

  /// HTML template for subscription confirmation email
  static String _buildSubscriptionConfirmationHtml({
    required String userName,
    required String planName,
    required String planKey,
    required Map<String, dynamic> subscriptionData,
  }) {
    // Get plan details
    final planDetails = _getPlanDetails(planKey);
    final subscriptionId = subscriptionData['id'] ?? 'N/A';
    
    // Get the correct plan name based on minutes
    final planName = _getPlanNameFromKey(planKey);
    
    // Calculate next billing date based on plan type
    final now = DateTime.now();
    final isAnnual = planKey.contains('annual');
    final nextBillingDate = isAnnual 
        ? DateTime(now.year + 1, now.month, now.day)
        : DateTime(now.year, now.month + 1, now.day);
    final formattedEndDate = '${nextBillingDate.day}/${nextBillingDate.month}/${nextBillingDate.year}';

    return '''
    <!DOCTYPE html>
    <html>
    <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>Welcome to ClipGen AI!</title>
        <style>
            @import url('https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700&display=swap');
            * {
                margin: 0;
                padding: 0;
                box-sizing: border-box;
            }
            body {
                font-family: 'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
                background: #f8fafc;
                margin: 0;
                padding: 40px 20px;
                min-height: 100vh;
            }
            .container {
                max-width: 800px;
                margin: 0 auto;
                background: #ffffff;
                border-radius: 16px;
                overflow: hidden;
                box-shadow: 0 10px 40px rgba(0, 0, 0, 0.1);
            }
            .header {
                background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
                padding: 50px 40px;
                text-align: center;
            }
            .logo {
                font-size: 28px;
                font-weight: 700;
                color: white;
                margin-bottom: 8px;
            }
            .header-title {
                font-size: 24px;
                font-weight: 600;
                color: white;
                margin-bottom: 8px;
            }
            .header-subtitle {
                font-size: 16px;
                color: rgba(255, 255, 255, 0.9);
                font-weight: 400;
            }
            .content {
                padding: 50px 40px;
                color: #374151;
            }
            .welcome-section {
                text-align: center;
                margin-bottom: 40px;
            }
            .success-badge {
                display: inline-block;
                background: #10b981;
                color: white;
                padding: 8px 16px;
                border-radius: 20px;
                font-size: 14px;
                font-weight: 600;
                margin-bottom: 20px;
            }
            .welcome-title {
                font-size: 32px;
                font-weight: 700;
                color: #1f2937;
                margin-bottom: 16px;
            }
            .welcome-message {
                font-size: 18px;
                color: #6b7280;
                line-height: 1.6;
                margin-bottom: 30px;
            }
            .plan-card {
                background: #f9fafb;
                border-radius: 12px;
                padding: 30px;
                margin: 30px 0;
                border: 1px solid #e5e7eb;
            }
            .plan-name {
                font-size: 24px;
                font-weight: 700;
                color: #1f2937;
                margin-bottom: 8px;
            }
            .plan-description {
                font-size: 16px;
                color: #6b7280;
                margin-bottom: 20px;
            }
            .plan-features {
                list-style: none;
                margin-bottom: 25px;
            }
            .plan-features li {
                margin-bottom: 12px;
                font-size: 15px;
                color: #374151;
            }
            .subscription-details {
                background: #f3f4f6;
                border-radius: 8px;
                padding: 20px;
                margin: 20px 0;
            }
            .detail-row {
                display: flex;
                justify-content: space-between;
                align-items: center;
                margin-bottom: 10px;
                font-size: 14px;
            }
            .detail-label {
                color: #6b7280;
                font-weight: 500;
            }
            .detail-value {
                color: #1f2937;
                font-weight: 600;
            }
            .detail-value.small {
                font-size: 12px;
                word-break: break-all;
            }
            .billing-info {
                background: #f3f4f6;
                border-radius: 8px;
                padding: 20px;
                margin: 30px 0;
            }
            .billing-info h3 {
                color: #1f2937;
                font-size: 16px;
                font-weight: 600;
                margin-bottom: 10px;
            }
            .billing-info p {
                color: #374151;
                font-size: 14px;
                line-height: 1.6;
                margin-bottom: 8px;
            }
            .cta-section {
                text-align: center;
                margin: 40px 0;
            }
            .cta-button {
                display: inline-block;
                background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
                color: white;
                text-decoration: none;
                padding: 16px 32px;
                border-radius: 8px;
                font-weight: 600;
                font-size: 16px;
                transition: all 0.3s ease;
                box-shadow: 0 4px 15px rgba(102, 126, 234, 0.3);
            }
            .cta-button:hover {
                transform: translateY(-2px);
                box-shadow: 0 6px 20px rgba(102, 126, 234, 0.4);
            }
            .footer {
                background: #f9fafb;
                padding: 30px 40px;
                text-align: center;
                border-top: 1px solid #e5e7eb;
            }
            .footer-text {
                color: #6b7280;
                font-size: 14px;
                line-height: 1.6;
                margin-bottom: 15px;
            }
            .footer-links {
                margin-top: 20px;
            }
            .footer-link {
                color: #667eea;
                text-decoration: none;
                margin: 0 15px;
                font-size: 14px;
            }
            .footer-link:hover {
                text-decoration: underline;
            }
            @media (max-width: 600px) {
                body {
                    padding: 20px 10px;
                }
                .container {
                    margin: 0;
                    border-radius: 12px;
                }
                .header, .content, .footer {
                    padding: 30px 20px;
                }
                .plan-card {
                    padding: 20px;
                }
            }
        </style>
    </head>
    <body>
        <div class="container">
            <div class="header">
                <div class="logo">ClipGen AI</div>
                <div class="header-title">${planName} Subscription Confirmed</div>
                <div class="header-subtitle">Your premium journey starts now</div>
            </div>
            
            <div class="content">
                <div class="welcome-section">
                    <div class="success-badge">Active Subscription</div>
                    <p class="welcome-message">
                        Hi ${userName.isNotEmpty ? userName : 'there'},<br>
                        Your ${planName} subscription is now active and ready to use.
                    </p>
                </div>

                <div class="plan-card">
                    <h2 class="plan-name">${planName} Plan</h2>
                    <p class="plan-description">${planDetails['description']}</p>
                    
                    <ul class="plan-features">
                        ${planDetails['features'].map((feature) => '''
                            <li>
                                ✅ ${feature}
                            </li>
                        ''').join('')}
                    </ul>

                    <div class="subscription-details">
                        <div class="detail-row">
                            <span class="detail-label">Subscription ID:</span>
                        </div>
                        <div class="detail-row">
                            <span class="detail-value small">${subscriptionId}</span>
                        </div>
                        <div class="detail-row">
                            <span class="detail-label">Next Billing Date:</span>
                            <span class="detail-value">${formattedEndDate}</span>
                        </div>
                        <div class="detail-row">
                            <span class="detail-label">Status:</span>
                            <span class="detail-value" style="color: #10b981;">Active</span>
                        </div>
                    </div>
                </div>

                <div class="billing-info">
                    <h3>Billing Information</h3>
                    <p>Your subscription will automatically renew on ${formattedEndDate}. The next payment will be charged automatically at the end of your current period.</p>
                    <p>To cancel your subscription, go to Settings in the app and click on "Payment" to access your billing portal where you can manage or cancel your subscription directly.</p>
                </div>

                <div class="cta-section">
                    <a href="https://clipgenai.site" class="cta-button">
                        Start Creating Now
                    </a>
                </div>
            </div>

            <div class="footer">
                <p class="footer-text">
                    Thank you for choosing ClipGen AI! We're excited to see what amazing content you'll create.
                </p>
                <p class="footer-text">
                    If you have any questions or need assistance, our support team is here to help.
                </p>
                <div class="footer-links">
                    <a href="https://clipgenai.site/support" class="footer-link">Support</a>
                    <a href="https://clipgenai.site/help" class="footer-link">Help Center</a>
                    <a href="https://clipgenai.site/contact" class="footer-link">Contact Us</a>
                </div>
                <p class="footer-text" style="margin-top: 20px; font-size: 12px; color: #9ca3af;">
                    © 2025 ClipGen AI. All rights reserved.
                </p>
            </div>
        </div>
    </body>
    </html>
    ''';
  }

  /// HTML template for video generation completed email
  static String _buildVideoGenerationCompletedHtml({
    required String userName,
    required int shortsCount,
    required String jobId,
  }) {
    return '''
    <!DOCTYPE html>
    <html>
    <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>Your AI Video Shorts Are Ready!</title>
        <style>
            @import url('https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700&display=swap');
            * {
                margin: 0;
                padding: 0;
                box-sizing: border-box;
            }
            body {
                font-family: 'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
                background: #f8fafc;
                margin: 0;
                padding: 40px 20px;
                min-height: 100vh;
            }
            .container {
                max-width: 800px;
                margin: 0 auto;
                background: #ffffff;
                border-radius: 16px;
                overflow: hidden;
                box-shadow: 0 10px 40px rgba(0, 0, 0, 0.1);
            }
            .header {
                background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
                padding: 50px 40px;
                text-align: center;
            }
            .logo {
                font-size: 28px;
                font-weight: 700;
                color: white;
                margin-bottom: 8px;
            }
            .header-title {
                font-size: 24px;
                font-weight: 600;
                color: white;
                margin-bottom: 8px;
            }
            .header-subtitle {
                font-size: 16px;
                color: rgba(255, 255, 255, 0.9);
                font-weight: 400;
            }
            .content {
                padding: 50px 40px;
                color: #374151;
            }
            .success-section {
                text-align: center;
                margin-bottom: 40px;
            }
            .success-badge {
                display: inline-block;
                background: #10b981;
                color: white;
                padding: 8px 16px;
                border-radius: 20px;
                font-size: 14px;
                font-weight: 600;
                margin-bottom: 20px;
            }
            .success-title {
                font-size: 32px;
                font-weight: 700;
                color: #1f2937;
                margin-bottom: 16px;
            }
            .success-message {
                font-size: 18px;
                color: #6b7280;
                line-height: 1.6;
                margin-bottom: 30px;
            }
            .stats-card {
                background: #f9fafb;
                border-radius: 12px;
                padding: 30px;
                margin: 30px 0;
                border: 1px solid #e5e7eb;
            }
            .stats-title {
                font-size: 24px;
                font-weight: 700;
                color: #1f2937;
                margin-bottom: 20px;
                text-align: center;
            }
            .stats-grid {
                display: grid;
                grid-template-columns: repeat(auto-fit, minmax(150px, 1fr));
                gap: 20px;
            }
            .stat-item {
                text-align: center;
                padding: 20px;
                background: #ffffff;
                border-radius: 8px;
                border: 1px solid #e5e7eb;
            }
            .stat-number {
                font-size: 32px;
                font-weight: 700;
                color: #667eea;
                margin-bottom: 8px;
            }
            .stat-label {
                font-size: 14px;
                color: #6b7280;
                font-weight: 500;
            }
            .cta-section {
                text-align: center;
                margin: 40px 0;
            }
            .cta-button {
                display: inline-block;
                background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
                color: white;
                text-decoration: none;
                padding: 16px 32px;
                border-radius: 8px;
                font-weight: 600;
                font-size: 16px;
                transition: all 0.3s ease;
                box-shadow: 0 4px 15px rgba(102, 126, 234, 0.3);
            }
            .cta-button:hover {
                transform: translateY(-2px);
                box-shadow: 0 6px 20px rgba(102, 126, 234, 0.4);
            }
            .job-info {
                background: #f3f4f6;
                border-radius: 8px;
                padding: 20px;
                margin: 20px 0;
            }
            .job-info h3 {
                color: #1f2937;
                margin-bottom: 10px;
                font-size: 16px;
                font-weight: 600;
            }
            .job-info p {
                color: #374151;
                font-size: 14px;
                line-height: 1.6;
                margin-bottom: 8px;
            }
            .footer {
                background: #f9fafb;
                padding: 30px 40px;
                text-align: center;
                border-top: 1px solid #e5e7eb;
            }
            .footer-text {
                color: #6b7280;
                font-size: 14px;
                line-height: 1.6;
                margin-bottom: 15px;
            }
            .footer-links {
                margin-top: 20px;
            }
            .footer-link {
                color: #667eea;
                text-decoration: none;
                margin: 0 15px;
                font-size: 14px;
            }
            .footer-link:hover {
                text-decoration: underline;
            }
            @media (max-width: 600px) {
                body {
                    padding: 20px 10px;
                }
                .container {
                    margin: 0;
                    border-radius: 12px;
                }
                .header, .content, .footer {
                    padding: 30px 20px;
                }
                .stats-card {
                    padding: 20px;
                }
                .stats-grid {
                    grid-template-columns: 1fr;
                }
            }
        </style>
    </head>
    <body>
        <div class="container">
            <div class="header">
                <div class="logo">ClipGen AI</div>
                <div class="header-title">Your Videos Are Ready!</div>
                <div class="header-subtitle">AI-powered content generation complete</div>
            </div>
            
            <div class="content">
                <div class="success-section">
                    <div class="success-badge">Generation Complete</div>
                    <h1 class="success-title">Your AI Video Shorts Are Ready</h1>
                    <p class="success-message">
                        Hi ${userName.isNotEmpty ? userName : 'there'},<br>
                        We've successfully generated ${shortsCount} amazing video short${shortsCount > 1 ? 's' : ''} for you using our advanced AI technology.
                    </p>
                </div>

                <div class="stats-card">
                    <h2 class="stats-title">Generation Results</h2>
                    <div class="stats-grid">
                        <div class="stat-item">
                            <div class="stat-number">${shortsCount}</div>
                            <div class="stat-label">Video Shorts Generated</div>
                        </div>
                        <div class="stat-item">
                            <div class="stat-number">AI</div>
                            <div class="stat-label">Powered Technology</div>
                        </div>
                        <div class="stat-item">
                            <div class="stat-number">HD</div>
                            <div class="stat-label">Quality Output</div>
                        </div>
                    </div>
                </div>

                <div class="job-info">
                    <h3>Generation Details</h3>
                    <p><strong>Job ID:</strong> ${jobId}</p>
                    <p><strong>Status:</strong> <span style="color: #10b981;">Completed Successfully</span></p>
                    <p><strong>Generated:</strong> ${DateTime.now().toString().split(' ')[0]}</p>
                </div>

                <div class="cta-section">
                    <a href="https://clipgenai.site" class="cta-button">
                        View Your Videos Now
                    </a>
                </div>
            </div>

            <div class="footer">
                <p class="footer-text">
                    Thank you for using ClipGen AI! We hope you love your new video content.
                </p>
                <p class="footer-text">
                    Need help or have questions? Our support team is always here to assist you.
                </p>
                <div class="footer-links">
                    <a href="https://clipgenai.site/support" class="footer-link">Support</a>
                    <a href="https://clipgenai.site/help" class="footer-link">Help Center</a>
                    <a href="https://clipgenai.site/contact" class="footer-link">Contact Us</a>
                </div>
                <p class="footer-text" style="margin-top: 20px; font-size: 12px; color: #9ca3af;">
                    © 2025 ClipGen AI. All rights reserved.
                </p>
            </div>
        </div>
    </body>
    </html>
    ''';
  }

  /// Get plan name based on plan key
  static String _getPlanNameFromKey(String planKey) {
    switch (planKey) {
      case 'starter':
      case 'starter_annual':
        return 'Starter';
      case 'premium':
      case 'premium_annual':
        return 'Premium';
      case 'enterprise':
      case 'enterprise_annual':
        return 'Enterprise';
      default:
        return 'Premium';
    }
  }

  /// Get plan details based on plan key
  static Map<String, dynamic> _getPlanDetails(String planKey) {
    final plans = {
      'starter': {
        'description': 'Perfect for getting started with AI video generation',
        'features': [
          'Minutes included: 150',
          'Storage: 500 MB',
          'Max upload: 200 MB',
          'Resolution: 1080x1920',
          'Extra minute price: €0,06/min'
        ]
      },
      'premium': {
        'description': 'Advanced features for content creators and professionals',
        'features': [
          'Minutes included: 600',
          'Storage: 1 GB',
          'Max file upload: 300 MB',
          'Resolution: 1080x1920',
          '5 organization members',
          'Extra minute price: €0,05/min'
        ]
      },
      'enterprise': {
        'description': 'Complete solution for teams and businesses',
        'features': [
          'Minutes included: 5000',
          'Storage: 10 GB',
          'Max upload: 500 MB',
          'Resolution: 1080x1920',
          '10 organization members',
          'Extra minute price: €0,04/min'
        ]
      },
      'starter_annual': {
        'description': 'Starter plan with annual billing - 2 months free!',
        'features': [
          'Minutes included: 1800',
          'Storage: 6 GB',
          'Max upload: 200 MB',
          'Resolution: 1080x1920',
          'Extra minute price: €0,06/min'
        ]
      },
      'premium_annual': {
        'description': 'Premium plan with annual billing - 2 months free!',
        'features': [
          'Minutes included: 7200',
          'Storage: 12 GB',
          'Max file upload: 300 MB',
          'Resolution: 1080x1920',
          '5 organization members',
          'Extra minute price: €0,05/min'
        ]
      },
      'enterprise_annual': {
        'description': 'Enterprise plan with annual billing - 2 months free!',
        'features': [
          'Minutes included: 60000',
          'Storage: 120 GB',
          'Max upload: 500 MB',
          'Resolution: 1080x1920',
          '10 organization members',
          'Extra minute price: €0,04/min'
        ]
      }
    };

    return plans[planKey] ?? {
      'description': 'Premium subscription plan',
      'features': [
        'AI-powered video generation',
        'Premium templates and effects',
        'High-quality exports',
        'Priority support'
      ]
    };
  }
}
