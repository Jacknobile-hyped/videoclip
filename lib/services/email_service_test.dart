import 'email_service.dart';

/// Test class for EmailService
/// This is a simple test to verify the email service functionality
class EmailServiceTest {
  static Future<void> testSubscriptionEmail() async {
    print('Testing subscription confirmation email...');
    
    final testSubscriptionData = {
      'id': 'sub_test123456789',
      'status': 'active',
      'current_period_end': DateTime.now().add(Duration(days: 30)).millisecondsSinceEpoch,
      'cancel_at_period_end': false,
    };
    
    final success = await EmailService.sendSubscriptionConfirmationEmail(
      email: 'test@example.com',
      userName: 'Test User',
      planName: 'Premium',
      planKey: 'premium',
      subscriptionData: testSubscriptionData,
    );
    
    if (success) {
      print('✅ Email test successful!');
    } else {
      print('❌ Email test failed!');
    }
  }
}
