import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

class StripeService {
  // URL del worker Cloudflare per questo progetto
  static const String _backendUrl = 'https://fragrant-sea-3a38.attilaspoch99.workers.dev';

  static Future<void> initializeStripe() async {
    final res = await http.get(Uri.parse('$_backendUrl/get-publishable-key'));
    if (res.statusCode != 200) {
      throw Exception('Stripe init failed: ${res.statusCode}');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final publishableKey = data['publishableKey'] as String?;
    if (publishableKey == null || publishableKey.isEmpty) {
      throw Exception('Publishable key missing');
    }
    Stripe.publishableKey = publishableKey;
    await Stripe.instance.applySettings();
  }

  static Future<Map<String, dynamic>?> _createSubscription({
    required String customerEmail,
    required String planKey,
    required bool hasUsedTrial,
    Map<String, dynamic>? userLocation,
    bool isAnnual = false,
  }) async {
    final endpoint = isAnnual ? '/create-annual-subscription' : '/create-subscription';
    debugPrint('[StripeService] Calling $endpoint planKey=$planKey email=$customerEmail hasLoc=${userLocation != null}');
    final res = await http.post(
      Uri.parse('$_backendUrl$endpoint'),
      headers: { 'Content-Type': 'application/json' },
      body: jsonEncode({
        'customer_email': customerEmail,
        'plan_key': planKey,
        'has_used_trial': hasUsedTrial,
        'user_location': userLocation,
      }),
    );
    debugPrint('[StripeService] Response ${res.statusCode}: ${res.body}');
    if (res.statusCode != 200) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return data['subscription'] as Map<String, dynamic>?
        ?? Map<String, dynamic>.from(data);
  }

  static Future<Map<String, dynamic>?> presentPaymentSheet({
    required BuildContext context,
    required String customerEmail,
    required String planKey,
    required bool hasUsedTrial,
    Map<String, dynamic>? userLocation,
    bool isAnnual = false,
  }) async {
    // Crea subscription e ottieni client secret dall'invoice payment_intent
    var subscription = await _createSubscription(
      customerEmail: customerEmail,
      planKey: planKey,
      hasUsedTrial: hasUsedTrial,
      userLocation: userLocation,
      isAnnual: isAnnual,
    );
    if (subscription == null) {
      throw Exception('Cannot create subscription');
    }

    String? clientSecret;
    // Prova a prendere direttamente dal campo opzionale payment_intent_client_secret
    if (subscription['payment_intent_client_secret'] is String && (subscription['payment_intent_client_secret'] as String).isNotEmpty) {
      clientSecret = subscription['payment_intent_client_secret'] as String;
      debugPrint('[StripeService] client_secret from summary field');
    }
    final latestInvoice = subscription['latest_invoice'];
    if (latestInvoice != null) {
      // Diversi formati di expand: oggetto o id
      final paymentIntent = latestInvoice['payment_intent'];
      if (paymentIntent is Map) {
        clientSecret = paymentIntent['client_secret'] as String?;
      } else if (paymentIntent is String) {
        // Se è solo un id, non abbiamo il client secret: fallback
        debugPrint('[StripeService] payment_intent is id string, missing client_secret (id: $paymentIntent)');
      }
    }
    if (clientSecret == null) {
      debugPrint('[StripeService] Missing client secret from subscription invoice. Attempting fallback PaymentIntent...');
      // Fallback: crea un PaymentIntent separato per raccogliere il metodo di pagamento
      final amount = _amountForPlanKey(planKey);
      if (amount != null && amount > 0) {
        final res = await http.post(
          Uri.parse('$_backendUrl/create-payment-intent'),
          headers: { 'Content-Type': 'application/json' },
          body: jsonEncode({
            'customer_email': customerEmail,
            'amount': amount,
            'user_location': userLocation,
          }),
        );
        debugPrint('[StripeService] Fallback create-payment-intent status=${res.statusCode} body=${res.body}');
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          clientSecret = data['clientSecret'] as String?;
        }
      }
      if (clientSecret == null) {
        debugPrint('[StripeService] Fallback also failed to provide client secret');
        throw Exception('Missing client secret');
      }
    }

    await Stripe.instance.initPaymentSheet(
      paymentSheetParameters: SetupPaymentSheetParameters(
        paymentIntentClientSecret: clientSecret,
        merchantDisplayName: 'ClipNuovo Premium',
        style: ThemeMode.system,
      ),
    );

    await Stripe.instance.presentPaymentSheet();

    final paymentIntentId = clientSecret.split('_secret_')[0];

    // Retrieve payment method used
    String? paymentMethodId;
    try {
      final pi = await Stripe.instance.retrievePaymentIntent(clientSecret);
      paymentMethodId = pi.paymentMethodId;
    } catch (_) {}

    return {
      'success': true,
      'payment_intent_id': paymentIntentId,
      'subscription': subscription,
      'plan_key': planKey,
      'is_annual': isAnnual,
      'payment_method_id': paymentMethodId,
    };
  }

  static int? _amountForPlanKey(String planKey) {
    switch (planKey) {
      case 'starter':
        return 890; // €8.90
      case 'premium':
        return 2990; // €29.90
      case 'enterprise':
        return 20000; // €200
      case 'starter_annual':
        return 9900; // €99
      case 'premium_annual':
        return 34900; // €349
      case 'enterprise_annual':
        return 224900; // €2249
      default:
        return null;
    }
  }
}



