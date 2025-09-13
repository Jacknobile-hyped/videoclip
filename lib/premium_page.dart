import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:ui';
import 'dart:math' as math;
import 'home_page.dart';
import 'videoclipAI_page.dart';
import 'settings_page.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'services/stripe_service.dart';
import 'payment_success_page.dart';
import 'package:url_launcher/url_launcher.dart';
import 'widgets/unified_navigation_bar.dart';

class PremiumPage extends StatefulWidget {
  const PremiumPage({super.key});

  static const String routeName = '/premium';

  @override
  State<PremiumPage> createState() => _PremiumPageState();
}

class _PremiumPageState extends State<PremiumPage> with TickerProviderStateMixin {
  final PageController _pageController = PageController(viewportFraction: 0.85);
  final ScrollController _scrollController = ScrollController();
  int _currentPage = 0;
  int _selectedPlan = 0; // 0: Gratuito, 1: Premium
  bool _isMenuExpanded = true; // Sempre aperta
  bool _isLoading = false;
  bool _isAnnual = false; // false: monthly, true: annual
  
 // Premium page index
  
  // User subscription data
  String? _currentPlanKey;
  bool _isPremium = false;
  
  // Animation controllers
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _loadUserSubscription();
    // Initialize Stripe publishable key
    StripeService.initializeStripe().catchError((e) {
      debugPrint('Stripe init error: $e');
    });
    
    
    // Scrolla la pagina verso il basso dopo che il widget è stato costruito
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToBottom();
    });
  }

  void _initializeAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    ));
    
    _fadeController.forward();
  }

  Future<void> _loadUserSubscription() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final subscriptionSnap = await FirebaseDatabase.instance
          .ref()
          .child('users/${user.uid}/subscription')
          .get();

      if (subscriptionSnap.exists && subscriptionSnap.value is Map) {
        final subscriptionData = Map<String, dynamic>.from(subscriptionSnap.value as Map);
        setState(() {
          _currentPlanKey = subscriptionData['plan_key'];
          _isPremium = subscriptionData['isPremium'] == true;
        });
        debugPrint('[PremiumPage] Current plan: $_currentPlanKey, isPremium: $_isPremium');
      }
    } catch (e) {
      debugPrint('[PremiumPage] Error loading subscription: $e');
    }
  }

  bool _isCurrentPlan() {
    if (_currentPlanKey == null) return false;
    
    // Determina la chiave del piano selezionato
    final selectedPlanKey = _isAnnual
        ? (_selectedPlan == 0
            ? 'starter_annual'
            : _selectedPlan == 1
                ? 'premium_annual'
                : 'enterprise_annual')
        : (_selectedPlan == 0
            ? 'starter'
            : _selectedPlan == 1
                ? 'premium'
                : 'enterprise');
    
    return _currentPlanKey == selectedPlanKey;
  }

  @override
  void dispose() {
    _pageController.dispose();
    _scrollController.dispose();
    _fadeController.dispose();
    super.dispose();
  }

  /// Scrolla la pagina verso il basso per mostrare i piani
  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final plans = [
      {
        'title': 'Starter',
        'price': '€8,90',
        'period': '/month',
        'gradient': [const Color(0xFF667eea), const Color(0xFF764ba2)],
      },
      {
        'title': 'Premium',
        'price': '€29,90',
        'period': '/month',
        'gradient': [const Color(0xFFFF6B6B), const Color(0xFFEE0979)],
      },
      {
        'title': 'Enterprise',
        'price': '€200',
        'period': '/month',
        'gradient': [const Color(0xFF00C9FF), const Color(0xFF92FE9D)],
      },
    ];

    final selectedGradient = plans[_selectedPlan]['gradient'] as List<Color>;
    
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Animated background like home page
          _buildAnimatedBackground(),
          
          // Floating Particles
          ...List.generate(20, (index) => _buildFloatingParticle(index)),
          CustomScrollView(
            controller: _scrollController,
            slivers: [
              SliverToBoxAdapter(
                child: _buildHeroHeader(context),
              ),
              SliverToBoxAdapter(
                child: _buildPlansCarousel(context),
              ),
              SliverPadding(
                padding: EdgeInsets.only(
                  bottom: 150 + MediaQuery.of(context).size.height * 0.13, // 170px + 7% dell'altezza dello schermo (ridotto di 10px)
                ),
              ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _buildStickyCTA(context),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroHeader(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      height: 192,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(top: 40),
        child: Center(
          child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 32),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
                borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.purple.withOpacity(0.3),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.purple.withOpacity(0.15),
                    blurRadius: 20,
                    spreadRadius: 6,
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 6,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                      Text(
                        'Unlock the full potential',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Ethnocentric',
                          shadows: [
                            Shadow(
                              color: Colors.black.withOpacity(0.3),
                              offset: const Offset(0, 2),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      // Toggle button for monthly/annual
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.purple.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildToggleOption('Monthly', !_isAnnual),
                            _buildToggleOption('Annual', _isAnnual),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToggleOption(String text, bool isSelected) {
    return GestureDetector(
      onTap: () {
        setState(() {
          _isAnnual = text == 'Annual';
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.purple.withOpacity(0.3) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: Colors.white,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildPlansCarousel(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final plans = _isAnnual ? [
      {
        'name': 'Starter',
        'price': '€99/year',
        'features': [
          {
            'text': 'Minutes included: 1800',
            'icon': Icons.timer_outlined,
            'isAvailable': true,
          },
          {
            'text': 'Storage: 6 GB',
            'icon': Icons.storage_outlined,
            'isAvailable': true,
          },
          {
            'text': 'Max upload: 200 MB',
            'icon': Icons.upload_outlined,
            'isAvailable': true,
          },
          {
            'text': 'Resolution: 1080x1920',
            'icon': Icons.high_quality_outlined,
            'isAvailable': true,
          },
          {
            'text': 'Extra minute price: €0,06/min',
            'icon': Icons.euro_outlined,
            'isAvailable': true,
          },
        ],
      },
      {
        'name': 'Premium',
        'price': '€349/year',
        'features': [
          {
            'text': 'Minutes included: 7200',
            'icon': Icons.timer,
            'isAvailable': true,
          },
          {
            'text': 'Storage: 12 GB',
            'icon': Icons.storage,
            'isAvailable': true,
          },
          {
            'text': 'Max file upload: 300 MB',
            'icon': Icons.upload,
            'isAvailable': true,
          },
          {
            'text': 'Resolution: 1080x1920',
            'icon': Icons.high_quality,
            'isAvailable': true,
          },
          {
            'text': '5 organization members',
            'icon': Icons.group,
            'isAvailable': true,
          },
          {
            'text': 'Extra minute price: €0,05/min',
            'icon': Icons.euro,
            'isAvailable': true,
          },
        ],
      },
      {
        'name': 'Enterprise',
        'price': '€2249/year',
        'features': [
          {
            'text': 'Minutes included: 60000',
            'icon': Icons.timer,
            'isAvailable': true,
          },
          {
            'text': 'Storage: 120 GB',
            'icon': Icons.storage,
            'isAvailable': true,
          },
          {
            'text': 'Max upload: 500 MB',
            'icon': Icons.upload,
            'isAvailable': true,
          },
          {
            'text': 'Resolution: 1080x1920',
            'icon': Icons.high_quality,
            'isAvailable': true,
          },
          {
            'text': '10 organization members',
            'icon': Icons.group,
            'isAvailable': true,
          },
          {
            'text': 'Extra minute price: €0,04/min',
            'icon': Icons.euro,
            'isAvailable': true,
          },
        ],
      },
    ] : [
      {
        'name': 'Starter',
        'price': '€8,90/month',
        'features': [
          {
            'text': 'Minutes included: 150',
            'icon': Icons.timer_outlined,
            'isAvailable': true,
          },
          {
            'text': 'Storage: 500 MB',
            'icon': Icons.storage_outlined,
            'isAvailable': true,
          },
          {
            'text': 'Max upload: 200 MB',
            'icon': Icons.upload_outlined,
            'isAvailable': true,
          },
          {
            'text': 'Resolution: 1080x1920',
            'icon': Icons.high_quality_outlined,
            'isAvailable': true,
          },
          {
            'text': 'Extra minute price: €0,06/min',
            'icon': Icons.euro_outlined,
            'isAvailable': true,
          },
        ],
      },
      {
        'name': 'Premium',
        'price': '€29,90/month',
        'features': [
          {
            'text': 'Minutes included: 600',
            'icon': Icons.timer,
            'isAvailable': true,
          },
          {
            'text': 'Storage: 1 GB',
            'icon': Icons.storage,
            'isAvailable': true,
          },
          {
            'text': 'Max file upload: 300 MB',
            'icon': Icons.upload,
            'isAvailable': true,
          },
          {
            'text': 'Resolution: 1080x1920',
            'icon': Icons.high_quality,
            'isAvailable': true,
          },
          {
            'text': '5 organization members',
            'icon': Icons.group,
            'isAvailable': true,
          },
          {
            'text': 'Extra minute price: €0,05/min',
            'icon': Icons.euro,
            'isAvailable': true,
          },
        ],
      },
      {
        'name': 'Enterprise',
        'price': '€200/month',
        'features': [
          {
            'text': 'Minutes included: 5000',
            'icon': Icons.timer,
            'isAvailable': true,
          },
          {
            'text': 'Storage: 10 GB',
            'icon': Icons.storage,
            'isAvailable': true,
          },
          {
            'text': 'Max upload: 500 MB',
            'icon': Icons.upload,
            'isAvailable': true,
          },
          {
            'text': 'Resolution: 1080x1920',
            'icon': Icons.high_quality,
            'isAvailable': true,
          },
          {
            'text': '10 organization members',
            'icon': Icons.group,
            'isAvailable': true,
          },
          {
            'text': 'Extra minute price: €0,04/min',
            'icon': Icons.euro,
            'isAvailable': true,
          },
        ],
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 30),
        SizedBox(
          height: 330,
          child: PageView.builder(
            controller: _pageController,
            onPageChanged: (index) {
              setState(() {
                _currentPage = index;
                _selectedPlan = index;
                _isMenuExpanded = true;
              });
            },
            padEnds: true,
            itemCount: plans.length,
            itemBuilder: (context, index) {
              final plan = plans[index];
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(
                    color: Colors.purple.withOpacity(0.3),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.purple.withOpacity(0.15),
                      blurRadius: 25,
                      spreadRadius: 8,
                    ),
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 6,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(25),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            plan['name'] as String,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
            color: Colors.white,
            fontFamily: 'Ethnocentric',
          ),
        ),
                      const SizedBox(height: 4),
                      ShaderMask(
                        shaderCallback: (Rect bounds) {
                          return LinearGradient(
                            colors: [
                              Color(0xFF667eea), // Colore iniziale: blu violaceo
                              Color(0xFF764ba2), // Colore finale: viola
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            transform: GradientRotation(135 * 3.14159 / 180), // 135 gradi
                          ).createShader(bounds);
                        },
                        child: Text(
                          plan['price'] as String,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      ...(plan['features'] as List<Map<String, dynamic>>).asMap().entries.map((entry) {
                        final index = entry.key;
                        final feature = entry.value;
                        final isLast = index == (plan['features'] as List).length - 1;
                        return Padding(
                          padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
                          child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: feature['isAvailable'] as bool
                                  ? ShaderMask(
                                      shaderCallback: (Rect bounds) {
                                        return LinearGradient(
                                          colors: [
                                            Color(0xFF667eea), // Colore iniziale: blu violaceo
                                            Color(0xFF764ba2), // Colore finale: viola
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          transform: GradientRotation(135 * 3.14159 / 180), // 135 gradi
                                        ).createShader(bounds);
                                      },
                                      child: Icon(
                                        feature['icon'] as IconData,
            color: Colors.white,
                                        size: 18,
                                      ),
                                    )
                                  : Icon(
                                      feature['icon'] as IconData,
                                      color: Colors.grey[400],
                                      size: 18,
                                    ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                feature['text'] as String,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                      }).toList(),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            plans.length,
            (index) => AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: _currentPage == index ? 24 : 8,
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                color: _currentPage == index
                    ? Colors.white
                    : Colors.white.withOpacity(0.4),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStickyCTA(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final plans = _isAnnual ? [
      {
        'title': 'Starter',
        'price': '€99',
        'period': '/year',
        'gradient': [const Color(0xFF667eea), const Color(0xFF764ba2)],
      },
      {
        'title': 'Premium',
        'price': '€349',
        'period': '/year',
        'gradient': [const Color(0xFFFF6B6B), const Color(0xFFEE0979)],
      },
      {
        'title': 'Enterprise',
        'price': '€2249',
        'period': '/year',
        'gradient': [const Color(0xFF00C9FF), const Color(0xFF92FE9D)],
      },
    ] : [
      {
        'title': 'Starter',
        'price': '€8,90',
        'period': '/month',
        'gradient': [const Color(0xFF667eea), const Color(0xFF764ba2)],
      },
      {
        'title': 'Premium',
        'price': '€29,90',
        'period': '/month',
        'gradient': [const Color(0xFFFF6B6B), const Color(0xFFEE0979)],
      },
      {
        'title': 'Enterprise',
        'price': '€200',
        'period': '/month',
        'gradient': [const Color(0xFF00C9FF), const Color(0xFF92FE9D)],
      },
    ];

    final selectedPlan = plans[_selectedPlan];

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
        border: Border.all(
          color: Colors.purple.withOpacity(0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.purple.withOpacity(0.15),
            blurRadius: 25,
            spreadRadius: 8,
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 6,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              selectedPlan['title'] as String,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            if (selectedPlan['savings'] != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                selectedPlan['savings'] as String,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: const Color(0xFF667eea),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          ShaderMask(
                            shaderCallback: (Rect bounds) {
                              return LinearGradient(
                                colors: [
                                  Color(0xFF667eea), // Colore iniziale: blu violaceo
                                  Color(0xFF764ba2), // Colore finale: viola
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                transform: GradientRotation(135 * 3.14159 / 180), // 135 gradi
                              ).createShader(bounds);
                            },
        child: Text(
                              selectedPlan['price'] as String,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          Text(
                            selectedPlan['period'] as String,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white.withOpacity(0.7),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 500),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: selectedPlan['gradient'] as List<Color>,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                        child: ElevatedButton(
                        onPressed: _isLoading ? null : () async {
                          if (_isCurrentPlan()) {
                            // Se è il piano corrente, apri il Customer Portal
                            debugPrint('[PremiumPage] Current plan tapped, opening Customer Portal');
                            await _handlePaymentRedirect();
                          } else {
                            // Altrimenti procedi con la selezione del piano
                            debugPrint('[PremiumPage] Select plan tapped. annual=$_isAnnual selected=$_selectedPlan');
                            await _onSelectPlan();
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : Text(
                                _isCurrentPlan() ? 'Manage Subscription' : 'Select this plan',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                  ),
                  // Spazio ridotto sotto i pulsanti (ridotto di 1cm = 40px)
                  SizedBox(height: MediaQuery.of(context).size.height * 0.10 - 75),
                  // Spazio aggiuntivo per posizionare il menu più in basso come nella home page
                  SizedBox(height: 100), // Aumentato di 2cm (80px) da 20 a 100
                ],
            ),
          ],
        ),
      ),
    );
  }

  /// Gestisce il reindirizzamento alla pagina di billing di Stripe
  Future<void> _handlePaymentRedirect() async {
    try {
      // URL del Customer Portal di Stripe
      const String portalUrl = 'https://billing.stripe.com/p/login/test_cNi8wP7akdHM2D9ekh8k800';
      
      final Uri url = Uri.parse(portalUrl);
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        throw Exception('Impossibile aprire il Customer Portal');
      }
    } catch (e) {
      print('Errore nell\'apertura del Customer Portal: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Errore nell\'apertura del Customer Portal: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _onSelectPlan() async {
    try {
      setState(() { _isLoading = true; });

      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // Get user email from profile
      final profileSnapshot = await FirebaseDatabase.instance
          .ref()
          .child('users/${user.uid}/profile')
          .get();
      
      if (!profileSnapshot.exists) {
        throw Exception('User profile not found');
      }
      
      final profileData = Map<String, dynamic>.from(profileSnapshot.value as Map);
      final userEmail = profileData['email'] as String?;
      
      if (userEmail == null || userEmail.isEmpty) {
        throw Exception('User email not found in profile');
      }

      // Determina chiave piano per il worker
      final planKey = _isAnnual
          ? (_selectedPlan == 0
              ? 'starter_annual'
              : _selectedPlan == 1
                  ? 'premium_annual'
                  : 'enterprise_annual')
          : (_selectedPlan == 0
              ? 'starter'
              : _selectedPlan == 1
                  ? 'premium'
                  : 'enterprise');
      debugPrint('[PremiumPage] planKey resolved: ' + planKey);

      // Prova a leggere location utente per tassazione
      Map<String, dynamic>? userLocation;
      try {
        final locSnap = await FirebaseDatabase.instance
            .ref()
            .child('users/${user.uid}/profile/location')
            .get();
        if (locSnap.exists && locSnap.value is Map) {
          userLocation = Map<String, dynamic>.from(locSnap.value as Map);
        }
      } catch (e) {
        debugPrint('[PremiumPage] read user location error: ' + e.toString());
      }
      debugPrint('[PremiumPage] userLocation: ' + (userLocation?.toString() ?? 'null'));

      final result = await StripeService.presentPaymentSheet(
        context: context,
        customerEmail: userEmail,
        planKey: planKey,
        hasUsedTrial: true,
        userLocation: userLocation,
        isAnnual: _isAnnual,
      );

      if (!mounted) return;
      debugPrint('[PremiumPage] StripeService.presentPaymentSheet result: ' + (result?.toString() ?? 'null'));
      if (result != null && result['success'] == true) {
        final subscription = Map<String, dynamic>.from(result['subscription']);
        debugPrint('[PremiumPage] Payment success. Sub: ${subscription.toString()}');
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PaymentSuccessPage(
              subscriptionData: subscription,
              planKey: planKey,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Payment error: $e'), backgroundColor: Colors.red),
        );
        debugPrint('[PremiumPage] Payment error: $e');
      }
    } finally {
      if (mounted) setState(() { _isLoading = false; });
    }
  }



  Widget _buildAnimatedBackground() {
    return Stack(
      children: [
        // Base gradient layer
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Container(
            height: MediaQuery.of(context).size.height * 2,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.purple.withOpacity(0.15),
                  Colors.blue.withOpacity(0.08),
                  Colors.transparent,
                  Colors.purple.withOpacity(0.12),
                  Colors.blue.withOpacity(0.06),
                ],
                stops: const [0.0, 0.2, 0.5, 0.8, 1.0],
              ),
            ),
          ),
        ),
        
        // Animated geometric shapes
        ...List.generate(8, (index) => _buildGeometricShape(index)),
      ],
    );
  }

  Widget _buildGeometricShape(int index) {
    final random = math.Random(index);
    final size = random.nextDouble() * 100 + 50;
    final opacity = random.nextDouble() * 0.1 + 0.05;
    final color = index % 2 == 0 ? Colors.purple : Colors.blue;
    final speed = random.nextDouble() * 0.3 + 0.1;
    
    return Positioned(
      left: random.nextDouble() * MediaQuery.of(context).size.width,
      top: random.nextDouble() * MediaQuery.of(context).size.height * 2,
      child: AnimatedBuilder(
        animation: _fadeController,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(0, -_fadeController.value * speed * 100),
            child: Transform.rotate(
              angle: _fadeController.value * 0.002 * (index + 1),
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: color.withOpacity(opacity),
                  shape: index % 3 == 0 ? BoxShape.circle : BoxShape.rectangle,
                  borderRadius: index % 3 == 0 ? null : BorderRadius.circular(20),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFloatingParticle(int index) {
    final random = math.Random(index);
    final size = random.nextDouble() * 6 + 3;
    final speed = random.nextDouble() * 0.5 + 0.1;
    
    return Positioned(
      left: random.nextDouble() * MediaQuery.of(context).size.width,
      top: random.nextDouble() * MediaQuery.of(context).size.height * 2,
      child: AnimatedBuilder(
        animation: _fadeController,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(0, -_fadeController.value * speed * 100),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: Colors.purple.withOpacity(0.4),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.purple.withOpacity(0.6),
                    blurRadius: 15,
                    spreadRadius: 3,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
