import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'dart:ui';
import 'dart:math' as math;
import 'dart:convert';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> with TickerProviderStateMixin {
  // Animation controllers
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late AnimationController _pulseController;
  late AnimationController _counterController;
  late AnimationController _minutesAnimationController;
  late AnimationController _dropdownController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _pulseAnimation;
  late Animation<double> _counterAnimation;
  late Animation<double> _minutesAnimation;
  late Animation<double> _dropdownAnimation;
  
  // Firebase
  final User? _currentUser = FirebaseAuth.instance.currentUser;
  final DatabaseReference _database = FirebaseDatabase.instance.ref();
  
  // User data
  String? _userName;
  String? _userEmail;
  String _selectedProfileImage = 'assets/profile.png';
  int _userCredits = 0;
  double _calculatedCredits = 0.0;
  bool _isLoading = true;
  
  // Image handling
  final ImagePicker _picker = ImagePicker();
  File? _selectedImageFile;
  bool _isUploadingImage = false;
  
  // Name editing
  final TextEditingController _nameController = TextEditingController();
  bool _isEditingName = false;
  
  // Dashboard data
  int _totalGenerations = 0;
  int _successfulGenerations = 0;
  int _failedGenerations = 0;
  int _pendingGenerations = 0;
  double _totalCost = 0.0;
  double _successRate = 0.0;
  double _averageCost = 0.0;
  Map<String, int> _periodGrowth = {};
  
  // Video quota data
  double _availableMinutes = 0.0;
  double _usedMinutes = 0.0;
  String _quotaStatus = 'Active';
  int _displayedMinutes = 0;
  double _minutesWheelProgress = 0.0;
  bool _hasAnimatedMinutes = false;
  bool _showProfileImagePicker = false;
  
  // Subscription data
  String _subscriptionPlan = 'starter';

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _loadUserData();
    _loadDashboardData();
  }

  void _initializeAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    
    _counterController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );
    
    _minutesAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    
    _dropdownController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    ));
    
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
    ));
    
    _pulseAnimation = Tween<double>(
      begin: 0.8,
      end: 1.2,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));
    
    _counterAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _counterController,
      curve: Curves.easeOutCubic,
    ));
    
    _minutesAnimation = Tween<double>(
      begin: 0.0,
      end: 0.0,
    ).animate(CurvedAnimation(
      parent: _minutesAnimationController,
      curve: Curves.easeOutCubic,
    ));
    
    _dropdownAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _dropdownController,
      curve: Curves.easeOutBack,
    ));
    
    // Listener for minutes animation
    _minutesAnimation.addListener(() {
      setState(() {
        // Per il conteggio dei numeri, anima fino al valore reale dei minuti
        _displayedMinutes = (_minutesAnimation.value * _availableMinutes).round();
        // Per la ruota, usa direttamente il valore dell'animazione (0-1)
        _minutesWheelProgress = _minutesAnimation.value;
      });
    });
    
    _fadeController.forward();
    _slideController.forward();
    _pulseController.repeat(reverse: true);
    _counterController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _pulseController.dispose();
    _counterController.dispose();
    _minutesAnimationController.dispose();
    _dropdownController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _startMinutesAnimation() {
    if (!mounted || _availableMinutes <= 0) return;
    
    // Anima sempre fino a 1.0 per la ruota (100% pieno)
    _minutesAnimation = Tween<double>(
      begin: 0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _minutesAnimationController,
      curve: Curves.easeOutCubic,
    ));
    
    _minutesWheelProgress = 0.0;
    
    _minutesAnimationController.forward(from: 0);
    _hasAnimatedMinutes = true;
  }

  Future<void> _loadUserData() async {
    if (_currentUser == null) {
      setState(() {
        _isLoading = false;
      });
      return;
    }
    
    try {
      final userSnapshot = await _database
          .child('users')
          .child(_currentUser!.uid)
          .get();
      
      if (userSnapshot.exists && userSnapshot.value is Map) {
        final userData = Map<String, dynamic>.from(userSnapshot.value as Map);
        setState(() {
          _userName = userData['profile']?['displayName'] ?? _currentUser!.displayName ?? 'User';
          _userEmail = userData['email'] ?? _currentUser!.email;
          _userCredits = userData['credits'] ?? 0;
          _selectedProfileImage = userData['profile']?['profileImageUrl'] ?? 'assets/profile.png';
        });
      }
      
      // Load video quota data separately
      await _loadVideoQuotaData();
      
      // Load subscription data
      await _loadSubscriptionData();
      
      setState(() {
        _isLoading = false;
      });
      
      // Calcola i crediti dopo aver caricato tutti i dati utente
      _calculateCredits();
    } catch (e) {
      print('Error loading user data: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _loadVideoQuotaData() async {
    if (_currentUser == null) return;
    
    try {
      final videoQuotaSnapshot = await _database
          .child('users')
          .child(_currentUser!.uid)
          .child('video_quota')
          .get();
      
      if (videoQuotaSnapshot.exists && videoQuotaSnapshot.value is Map) {
        final videoQuotaData = Map<String, dynamic>.from(videoQuotaSnapshot.value as Map);
        setState(() {
          _availableMinutes = (videoQuotaData['available_minutes'] ?? 0).toDouble();
          _usedMinutes = (videoQuotaData['used_minutes'] ?? 0).toDouble();
          _quotaStatus = _availableMinutes > _usedMinutes ? 'Active' : 'Exhausted';
        });
        
        
        // Start minutes animation
        if (_availableMinutes > 0) {
          _startMinutesAnimation();
        }
      }
    } catch (e) {
      print('Error loading video quota data: $e');
    }
  }

  Future<void> _loadSubscriptionData() async {
    if (_currentUser == null) return;
    
    try {
      final subscriptionSnapshot = await _database
          .child('users')
          .child(_currentUser!.uid)
          .child('subscription')
          .child('plan_key')
          .get();
      
      if (subscriptionSnapshot.exists) {
        setState(() {
          _subscriptionPlan = subscriptionSnapshot.value as String? ?? 'starter';
        });
        
      }
    } catch (e) {
      print('Error loading subscription data: $e');
    }
  }

  Future<void> _loadDashboardData() async {
    if (_currentUser == null) {
      return;
    }
    
    try {
      // Load job history to get all videos and their statuses
      final jobsSnapshot = await _database
          .child('users')
          .child(_currentUser!.uid)
          .child('videos')
          .get();
      
      int totalGenerations = 0;
      int successfulGenerations = 0;
      int failedGenerations = 0;
      int pendingGenerations = 0;
      double totalCost = 0.0;
      Map<String, int> periodGrowth = {};
      
      // Process job history - count all videos and their statuses
      if (jobsSnapshot.exists && jobsSnapshot.value is Map) {
        final jobsData = Map<String, dynamic>.from(jobsSnapshot.value as Map);
        jobsData.forEach((key, value) {
          if (value is Map) {
            final jobData = Map<String, dynamic>.from(value);
            final status = jobData['status'] as String? ?? 'unknown';
            
            totalGenerations++;
            
            if (status == 'COMPLETED') {
              successfulGenerations++;
              
              // Calculate cost based on video duration and subscription plan
              if (jobData.containsKey('youtube_url')) {
                // Get price per minute based on subscription plan
                double pricePerMinute = _getPricePerMinute(_subscriptionPlan);
                // Estimate cost based on average video length (5 minutes)
                totalCost += 5.0 * pricePerMinute;
              }
              
              // Track period growth
              if (jobData.containsKey('completion_date')) {
                final date = DateTime.tryParse(jobData['completion_date']);
                if (date != null) {
                  final monthKey = '${date.year}-${date.month.toString().padLeft(2, '0')}';
                  periodGrowth[monthKey] = (periodGrowth[monthKey] ?? 0) + 1;
                }
              }
            } else if (status == 'FAILED') {
              failedGenerations++;
            } else if (status == 'PROCESSING') {
              pendingGenerations++;
            }
          }
        });
      }
      
      // Calculate derived metrics
      final successRate = totalGenerations > 0 ? (successfulGenerations / totalGenerations) * 100 : 0.0;
      final averageCost = successfulGenerations > 0 ? totalCost / successfulGenerations : 0.0;
      
      setState(() {
        _totalGenerations = totalGenerations;
        _successfulGenerations = successfulGenerations;
        _failedGenerations = failedGenerations;
        _pendingGenerations = pendingGenerations;
        _totalCost = totalCost;
        _successRate = successRate;
        _averageCost = averageCost;
        _periodGrowth = periodGrowth;
      });
      
      
    } catch (e) {
      print('Error loading dashboard data: $e');
    }
  }

  double _getPricePerMinute(String subscriptionPlan) {
    switch (subscriptionPlan.toLowerCase()) {
      case 'starter_annual':
      case 'starter':
        return 0.06; // 0.06 euro per minute
      case 'premium_annual':
      case 'premium':
        return 0.05; // 0.05 euro per minute
      case 'enterprise_annual':
      case 'enterprise':
        return 0.04; // 0.04 euro per minute
      default:
        return 0.06; // Default to starter pricing
    }
  }

  void _calculateCredits() {
    // Calcola i crediti disponibili: (minuti disponibili * prezzo per minuto) - costo totale speso
    double pricePerMinute = _getPricePerMinute(_subscriptionPlan);
    double totalAvailableValue = _availableMinutes * pricePerMinute;
    double newCalculatedCredits = totalAvailableValue - _totalCost;
    
    // Assicurati che i crediti non siano negativi
    if (newCalculatedCredits < 0) {
      newCalculatedCredits = 0.0;
    }
    
    setState(() {
      _calculatedCredits = newCalculatedCredits;
    });
  }

  Future<void> _refreshData() async {
    setState(() {
      _isLoading = true;
    });
    
    // Restart animations
    _counterController.reset();
    _counterController.forward();
    
    await Future.wait([
      _loadUserData(),
      _loadDashboardData(),
    ]);
    
    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _updateUserName(String newName) async {
    if (_currentUser == null || newName.trim().isEmpty) return;
    
    try {
      await _database
          .child('users')
          .child(_currentUser!.uid)
          .child('profile')
          .child('displayName')
          .set(newName.trim());
      
      setState(() {
        _userName = newName.trim();
        _isEditingName = false;
      });
      
      // Show success message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Nome aggiornato con successo!'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('Error updating user name: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Errore durante l\'aggiornamento del nome'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _showEditNameDialog() {
    _nameController.text = _userName ?? '';
    
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.grey[900],
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Edit Name',
            style: TextStyle(
              color: Colors.white,
              fontFamily: 'Ethnocentric',
              fontSize: 18,
            ),
          ),
          content: TextField(
            controller: _nameController,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Inserisci il tuo nome',
              hintStyle: TextStyle(color: Colors.grey[400]),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.purple.withOpacity(0.5)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.purple),
              ),
            ),
            maxLength: 12,
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.grey),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                if (_nameController.text.trim().isNotEmpty) {
                  _updateUserName(_nameController.text);
                  Navigator.of(context).pop();
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purple,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Save',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Start minutes animation if not already animated
    if (!_hasAnimatedMinutes && _availableMinutes > 0) {
      _startMinutesAnimation();
    }
    
    if (_isLoading) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: _buildAnimatedBackground(),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTap: () {
          if (_showProfileImagePicker) {
            setState(() {
              _showProfileImagePicker = false;
            });
            _dropdownController.reverse();
          }
        },
        child: Stack(
        children: [
          // Animated Background
          _buildAnimatedBackground(),
          
          // Floating Particles
          ...List.generate(20, (index) => _buildFloatingParticle(index)),
          
          // Main content
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 100),
                  
                  // Profile Header
                  _buildProfileHeader(),
                  
                  // Profile image picker dropdown (outside the card)
                  if (_showProfileImagePicker)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: AnimatedBuilder(
                        animation: _dropdownAnimation,
                        builder: (context, child) {
                          return Transform.scale(
                            scale: _dropdownAnimation.value,
                            child: Opacity(
                              opacity: _dropdownAnimation.value.clamp(0.0, 1.0),
                              child: _buildProfileImagePicker(),
                            ),
                          );
                        },
                      ),
                    ),
                  
                  const SizedBox(height: 32),
                  
                  // Available Minutes Wheel
                  _buildMinutesWheel(),
                  
                  const SizedBox(height: 24),
                  
                  // Account Status
                  _buildAccountStatus(),
                  
                  const SizedBox(height: 24),
                  
                  // Dashboard Overview
                  _buildDashboardOverview(),
                  
                  const SizedBox(height: 24),
                  
                  // Detailed Statistics
                  _buildDetailedStatistics(),
                  
                  const SizedBox(height: 24),
                  
                  // Interactive Chart
                  _buildInteractiveChart(),
                  
                  const SizedBox(height: 20), // Reduced bottom padding
                ],
              ),
            ),
          ),
          
          // Floating header
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: _buildFloatingHeader(),
            ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _buildFloatingHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      margin: const EdgeInsets.only(top: 20, bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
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
          child: Row(
            children: [
              IconButton(
                icon: const Icon(
                  Icons.arrow_back,
                  color: Colors.white,
                  size: 24,
                ),
                onPressed: () => Navigator.pop(context),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  'Profile',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 0.5,
                    fontFamily: 'Ethnocentric',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader() {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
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
          child: Column(
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _showProfileImagePicker = !_showProfileImagePicker;
                      });
                      
                      if (_showProfileImagePicker) {
                        _dropdownController.forward();
                      } else {
                        _dropdownController.reverse();
                      }
                    },
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF667eea).withOpacity(0.3),
                            blurRadius: 8,
                            spreadRadius: 0,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: ClipOval(
                        child: _selectedProfileImage.startsWith('http')
                            ? Image.network(
                                _selectedProfileImage,
                                width: 60,
                                height: 60,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Image.asset(
                                    'assets/profile.png',
                                    width: 60,
                                    height: 60,
                                    fit: BoxFit.cover,
                                  );
                                },
                              )
                            : Image.asset(
                                _selectedProfileImage,
                                width: 60,
                                height: 60,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Image.asset(
                                    'assets/profile.png',
                                    width: 60,
                                    height: 60,
                                    fit: BoxFit.cover,
                                  );
                                },
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _userName ?? 'User',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  fontFamily: 'Ethnocentric',
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: _showEditNameDialog,
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.purple.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.purple.withOpacity(0.5),
                                    width: 1,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.edit,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _userEmail ?? 'user@example.com',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.white.withOpacity(0.7),
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAccountStatus() {
    return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.purple.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),
                  const Text(
                    'Account Status',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontFamily: 'Ethnocentric',
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Center(
                child: SizedBox(
                  width: double.infinity,
                  child: _buildStatusCard(
                    'Credits Available',
                    '€${_calculatedCredits.toStringAsFixed(2)}',
                    Icons.monetization_on,
                    const Color(0xFF4CAF50),
                    isCreditsCard: true,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _buildStatusCard(
                      'Status',
                      _quotaStatus,
                      Icons.check_circle,
                      _quotaStatus == 'Active' ? const Color(0xFF4CAF50) : const Color(0xFFFF9800),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildStatusCard(
                      'Used Minutes',
                      '${_usedMinutes.toStringAsFixed(1)} min',
                      Icons.timer,
                      const Color(0xFF9C27B0),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
  }

  Widget _buildStatusCard(String title, String value, IconData icon, Color color, {bool isCreditsCard = false}) {
    return Container(
      padding: EdgeInsets.all(isCreditsCard ? 24 : 16),
      decoration: BoxDecoration(
        color: color.withOpacity(isCreditsCard ? 0.15 : 0.1),
        borderRadius: BorderRadius.circular(isCreditsCard ? 20 : 16),
        border: Border.all(
          color: color.withOpacity(isCreditsCard ? 0.4 : 0.3),
          width: isCreditsCard ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(isCreditsCard ? 0.3 : 0.2),
            blurRadius: isCreditsCard ? 12 : 8,
            spreadRadius: isCreditsCard ? 2 : 1,
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(
            icon,
            color: color,
            size: isCreditsCard ? 32 : 24,
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: isCreditsCard ? 24 : 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: TextStyle(
              fontSize: isCreditsCard ? 14 : 12,
              color: Colors.white.withOpacity(0.7),
              fontWeight: isCreditsCard ? FontWeight.w600 : FontWeight.normal,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildVideoQuotaCard() {
    final progress = _availableMinutes > 0 ? _usedMinutes / _availableMinutes : 0.0;
    final remainingMinutes = _availableMinutes - _usedMinutes;
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF2196F3).withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF2196F3).withOpacity(0.3),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2196F3).withOpacity(0.2),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        children: [
          const Icon(
            Icons.video_library,
            color: Color(0xFF2196F3),
            size: 24,
          ),
          const SizedBox(height: 8),
          Text(
            '${remainingMinutes.toStringAsFixed(1)} min',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2196F3),
            ),
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: progress,
            backgroundColor: const Color(0xFF2196F3).withOpacity(0.2),
            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF2196F3)),
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 4),
          Text(
            'Video Quota',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withOpacity(0.7),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }


  Widget _buildDashboardOverview() {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
             const Text(
               'Dashboard Overview',
               style: TextStyle(
                 fontSize: 18,
                 fontWeight: FontWeight.bold,
                 color: Colors.white,
                 fontFamily: 'Ethnocentric',
                 letterSpacing: 0.5,
               ),
             ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _buildOverviewCard(
                    'Total Generations',
                    _totalGenerations.toString(),
                    Icons.video_library,
                    const Color(0xFF667eea),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildOverviewCard(
                    'Success Rate',
                    '${_successRate.toStringAsFixed(1)}%',
                    Icons.trending_up,
                    const Color(0xFF4CAF50),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildOverviewCard(
                    'Total Cost',
                    '\$${_totalCost.toStringAsFixed(2)}',
                    Icons.attach_money,
                    const Color(0xFFFF9800),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildOverviewCard(
                    'Average Cost',
                    '\$${_averageCost.toStringAsFixed(2)}',
                    Icons.analytics,
                    const Color(0xFF9C27B0),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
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
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: color,
              size: 24,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withOpacity(0.7),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildDetailedStatistics() {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
             const Text(
               'Detailed Statistics',
               style: TextStyle(
                 fontSize: 18,
                 fontWeight: FontWeight.bold,
                 color: Colors.white,
                 fontFamily: 'Ethnocentric',
                 letterSpacing: 0.5,
               ),
             ),
            const SizedBox(height: 20),
            _buildStatisticItem(
              'Completed',
              _successfulGenerations.toString(),
              Icons.check_circle,
              const Color(0xFF4CAF50),
            ),
            const SizedBox(height: 12),
            _buildStatisticItem(
              'Failed',
              _failedGenerations.toString(),
              Icons.cancel,
              const Color(0xFFF44336),
            ),
            const SizedBox(height: 12),
            _buildStatisticItem(
              'Processing',
              _pendingGenerations.toString(),
              Icons.hourglass_empty,
              const Color(0xFFFF9800),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatisticItem(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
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
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: color,
              size: 24,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Current count and performance metrics',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withOpacity(0.7),
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveChart() {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.08),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.purple.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.bar_chart,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),
                   const Text(
                     'Performance Chart',
                     style: TextStyle(
                       fontSize: 14,
                       fontWeight: FontWeight.bold,
                       color: Colors.white,
                       fontFamily: 'Ethnocentric',
                       letterSpacing: 0.5,
                     ),
                   ),
                ],
              ),
              const SizedBox(height: 24),
              _buildChart(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChart() {
    final maxValue = math.max(_successfulGenerations, math.max(_failedGenerations, _pendingGenerations));
    final maxHeight = 120.0;
    
    return AnimatedBuilder(
      animation: _counterAnimation,
      builder: (context, child) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _buildChartBar(
              'Completed',
              _successfulGenerations,
              maxValue,
              maxHeight,
              const Color(0xFF4CAF50),
            ),
            _buildChartBar(
              'Failed',
              _failedGenerations,
              maxValue,
              maxHeight,
              const Color(0xFFF44336),
            ),
            _buildChartBar(
              'Processing',
              _pendingGenerations,
              maxValue,
              maxHeight,
              const Color(0xFFFF9800),
            ),
          ],
        );
      },
    );
  }

  Widget _buildChartBar(String label, int value, int maxValue, double maxHeight, Color color) {
    final height = maxValue > 0 ? (value / maxValue) * maxHeight * _counterAnimation.value : 0.0;
    
    return Column(
      children: [
        Container(
          width: 40,
          height: height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                color,
                color.withOpacity(0.7),
              ],
            ),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(8),
              topRight: Radius.circular(8),
            ),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.3),
                blurRadius: 8,
                spreadRadius: 1,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          value.toString(),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.white.withOpacity(0.7),
          ),
        ),
      ],
    );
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

  Widget _buildMinutesWheel() {
    const List<Color> minutesGradient = [
      Color(0xFF667eea),
      Color(0xFF764ba2),
    ];
    
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withOpacity(0.2),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.4),
                blurRadius: 25,
                spreadRadius: 1,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: Colors.white.withOpacity(0.1),
                blurRadius: 2,
                spreadRadius: -2,
                offset: const Offset(0, 2),
              ),
            ],
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withOpacity(0.2),
                Colors.white.withOpacity(0.1),
              ],
            ),
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 24),
              
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 200,
                      height: 200,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: minutesGradient[0].withOpacity(0.15),
                            blurRadius: 20,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 200,
                            height: 200,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.grey[800],
                            ),
                          ),
                          SizedBox(
                            width: 200,
                            height: 200,
                            child: CustomPaint(
                              painter: GradientCircularProgressPainter(
                                progress: _minutesWheelProgress,
                                strokeWidth: 20,
                                backgroundColor: Colors.grey[800]!,
                                gradient: LinearGradient(
                                  colors: minutesGradient,
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  transform: GradientRotation(135 * 3.14159 / 180),
                                ),
                              ),
                            ),
                          ),
                          
                          Container(
                            width: 160,
                            height: 160,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.grey[900],
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.grey.withOpacity(0.1),
                                  blurRadius: 5,
                                  spreadRadius: 1,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                          
                          Container(
                            width: 160,
                            height: 160,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  Colors.white,
                                  Colors.white.withOpacity(0.95),
                                ],
                                stops: const [0.7, 1.0],
                              ),
                            ),
                          ),
                          
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              ShaderMask(
                                shaderCallback: (Rect bounds) {
                                  return LinearGradient(
                                    colors: minutesGradient,
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    transform: GradientRotation(135 * 3.14159 / 180),
                                  ).createShader(bounds);
                                },
                                child: Text(
                                  _displayedMinutes.toString(),
                                  style: TextStyle(
                                    fontSize: 48,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    height: 0.9,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 24),
                    
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            minutesGradient[0].withOpacity(0.1),
                            minutesGradient[1].withOpacity(0.1),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          transform: GradientRotation(135 * 3.14159 / 180),
                        ),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: ShaderMask(
                        shaderCallback: (Rect bounds) {
                          return LinearGradient(
                            colors: minutesGradient,
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            transform: GradientRotation(135 * 3.14159 / 180),
                          ).createShader(bounds);
                        },
                        child: Text(
                          'Your available minutes',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileImagePicker() {
    final profileImages = [
      'assets/profile.png',
      'assets/profile4.png',
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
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
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              ...profileImages.map((imagePath) => _buildProfileImageOption(imagePath)),
            ],
          ),
          const SizedBox(height: 16),
          // Bottone per caricare dalla galleria
          _buildGalleryUploadButton(),
        ],
      ),
    );
  }

  Widget _buildProfileImageOption(String imagePath) {
    final isSelected = _selectedProfileImage == imagePath;
    
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          _selectProfileImage(imagePath);
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(4),
          margin: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.transparent,
            shape: BoxShape.circle,
            border: isSelected 
                ? Border.all(color: Colors.purple, width: 3)
                : null,
          ),
          child: Stack(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: imagePath.startsWith('http')
                      ? Image.network(
                          imagePath,
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              color: Colors.grey[800],
                              child: const Icon(
                                Icons.person,
                                color: Colors.white,
                                size: 28,
                              ),
                            );
                          },
                        )
                      : Image.asset(
                          imagePath,
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              color: Colors.grey[800],
                              child: const Icon(
                                Icons.person,
                                color: Colors.white,
                                size: 28,
                              ),
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGalleryUploadButton() {
    return Container(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _isUploadingImage ? null : _pickImageFromGallery,
        icon: _isUploadingImage 
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : const Icon(Icons.photo_library, size: 20),
        label: Text(
          _isUploadingImage ? 'Loading...' : 'Load from Gallery',
          style: const TextStyle(fontSize: 14),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.purple.withOpacity(0.2),
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: Colors.purple.withOpacity(0.5),
              width: 1,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
    );
  }

  void _selectProfileImage(String imagePath) async {
    setState(() {
      _selectedProfileImage = imagePath;
      _showProfileImagePicker = false;
    });
    
    _dropdownController.reverse();

    // Save to Firebase
    if (_currentUser != null) {
      try {
        await _database
            .child('users')
            .child(_currentUser!.uid)
            .child('profile')
            .child('profileImageUrl')
            .set(imagePath);
        
        // Update profile image in all organizations where user is a member
        await _updateProfileImageInOrganizations(imagePath);
      } catch (e) {
        print('Error saving profile image: $e');
      }
    }
  }

  Future<void> _pickImageFromGallery() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
      );
      
      if (image != null) {
        setState(() {
          _selectedImageFile = File(image.path);
        });
        
        // Upload image to Cloudflare
        await _uploadImageToCloudflare();
      }
    } catch (e) {
      print('Error picking image: $e');
    }
  }

  String _bytesToHex(List<int> bytes) {
    return bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  Future<void> _updateProfileImageInOrganizations(String profileImageUrl) async {
    if (_currentUser == null) return;
    
    try {
      // Get user's organization info
      final userOrgSnapshot = await _database
          .child('users')
          .child(_currentUser!.uid)
          .child('organization')
          .get();
      
      if (userOrgSnapshot.exists && userOrgSnapshot.value is Map) {
        final orgData = Map<String, dynamic>.from(userOrgSnapshot.value as Map<dynamic, dynamic>);
        final orgId = orgData['id'] as String?;
        
        if (orgId != null) {
          // Update profile image in the organization members list
          await _database
              .child('users')
              .child('users')
              .child(orgId)
              .child('organizations')
              .child('members')
              .child(_currentUser!.uid)
              .child('profileImage')
              .set(profileImageUrl);
        }
      }
    } catch (e) {
      print('Error updating profile image in organizations: $e');
    }
  }

  Future<void> _uploadImageToCloudflare() async {
    if (_selectedImageFile == null || _currentUser == null) return;

    try {
      setState(() {
        _isUploadingImage = true;
      });

      // Cloudflare R2 credentials - usando le stesse credenziali di instagram_upload_page.dart
      final String accessKeyId = '5e181628bad7dc5481c92c6f3899efd6';
      final String secretKey = '457366ba03debc4749681c3295b1f3afb10d438df3ae58e2ac883b5fb1b9e5b1';
      final String endpoint = 'https://3cd9209da4d0a20e311d486fc37f1a71.r2.cloudflarestorage.com';
      final String bucketName = 'videos'; // Usa il bucket esistente come in instagram_upload_page.dart
      final String accountId = '3d945eb681944ec5965fecf275e41a9b';
      final String region = 'auto';
      
      // Generate a unique filename for profile image in a subfolder
      final String fileExtension = path.extension(_selectedImageFile!.path);
      final String fileName = 'profile_${_currentUser!.uid}_${DateTime.now().millisecondsSinceEpoch}$fileExtension';
      final String fileKey = 'profile_images/$fileName'; // Organizza in sottocartella
      
      // Get file bytes and size
      final bytes = await _selectedImageFile!.readAsBytes();
      final contentLength = bytes.length;
      
      // Calcola l'hash SHA-256 del contenuto
      final List<int> contentHash = sha256.convert(bytes).bytes;
      final String payloadHash = _bytesToHex(contentHash);
      
      // Set up request information
      final String httpMethod = 'PUT';
      final String contentType = 'image/jpeg';
      
      // SigV4 richiede data in formato ISO8601
      final now = DateTime.now().toUtc();
      final String amzDate = DateFormat("yyyyMMdd'T'HHmmss'Z'").format(now);
      final String dateStamp = DateFormat("yyyyMMdd").format(now);
      
      // Host e URI
      final Uri uri = Uri.parse('$endpoint/$bucketName/$fileKey');
      final String host = uri.host;
      
      // Canonical request
      final Map<String, String> headers = {
        'host': host,
        'content-type': contentType,
        'x-amz-content-sha256': payloadHash,
        'x-amz-date': amzDate
      };
      
      String canonicalHeaders = '';
      String signedHeaders = '';
      
      // Ordina gli header in ordine lessicografico
      final sortedHeaderKeys = headers.keys.toList()..sort();
      for (final key in sortedHeaderKeys) {
        canonicalHeaders += '${key.toLowerCase()}:${headers[key]}\n';
        signedHeaders += '${key.toLowerCase()};';
      }
      signedHeaders = signedHeaders.substring(0, signedHeaders.length - 1);
      
      // Canonical request
      final String canonicalUri = '/$bucketName/$fileKey';
      final String canonicalQueryString = '';
      final String canonicalRequest = '$httpMethod\n$canonicalUri\n$canonicalQueryString\n$canonicalHeaders\n$signedHeaders\n$payloadHash';
      
      // String to sign
      final String algorithm = 'AWS4-HMAC-SHA256';
      final String scope = '$dateStamp/$region/s3/aws4_request';
      final String stringToSign = '$algorithm\n$amzDate\n$scope\n${_bytesToHex(sha256.convert(utf8.encode(canonicalRequest)).bytes)}';
      
      // Firma
      List<int> getSignatureKey(String key, String dateStamp, String regionName, String serviceName) {
        final kDate = Hmac(sha256, utf8.encode('AWS4$key')).convert(utf8.encode(dateStamp)).bytes;
        final kRegion = Hmac(sha256, kDate).convert(utf8.encode(regionName)).bytes;
        final kService = Hmac(sha256, kRegion).convert(utf8.encode(serviceName)).bytes;
        final kSigning = Hmac(sha256, kService).convert(utf8.encode('aws4_request')).bytes;
        return kSigning;
      }
      
      final signingKey = getSignatureKey(secretKey, dateStamp, region, 's3');
      final signature = _bytesToHex(Hmac(sha256, signingKey).convert(utf8.encode(stringToSign)).bytes);
      
      // Authorization header
      final String authorizationHeader = '$algorithm Credential=$accessKeyId/$scope, SignedHeaders=$signedHeaders, Signature=$signature';
      
      // Create request URL
      final String uploadUrl = '$endpoint/$bucketName/$fileKey';
      
      // Create request with headers
      final http.Request request = http.Request('PUT', Uri.parse(uploadUrl));
      request.headers['Host'] = host;
      request.headers['Content-Type'] = contentType;
      request.headers['Content-Length'] = contentLength.toString();
      request.headers['X-Amz-Content-Sha256'] = payloadHash;
      request.headers['X-Amz-Date'] = amzDate;
      request.headers['Authorization'] = authorizationHeader;
      
      // Add file body
      request.bodyBytes = bytes;
      
      // Send the request
      final response = await http.Client().send(request);
      final responseBody = await response.stream.bytesToString();
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        // Generate public URL nel formato corretto
        final String publicUrl = 'https://pub-$accountId.r2.dev/$fileKey';
        
        // Save to Firebase
        await _database
            .child('users')
            .child(_currentUser!.uid)
            .child('profile')
            .child('profileImageUrl')
            .set(publicUrl);
        
        // Update profile image in all organizations where user is a member
        await _updateProfileImageInOrganizations(publicUrl);
        
        setState(() {
          _selectedProfileImage = publicUrl;
          _showProfileImagePicker = false;
        });
        
        _dropdownController.reverse();
        
      } else {
        throw Exception('Errore nel caricamento su Cloudflare R2: Codice ${response.statusCode}, Risposta: $responseBody');
      }
    } catch (e) {
      print('Error uploading image: $e');
    } finally {
      setState(() {
        _isUploadingImage = false;
      });
    }
  }

}

// Custom painter for gradient circular progress indicator
class GradientCircularProgressPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Color backgroundColor;
  final LinearGradient gradient;

  GradientCircularProgressPainter({
    required this.progress,
    required this.strokeWidth,
    required this.backgroundColor,
    required this.gradient,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    // Draw background circle
    final backgroundPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, backgroundPaint);

    // Draw progress arc with gradient
    final progressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    // Create gradient shader
    final rect = Rect.fromCircle(center: center, radius: radius);
    final shader = gradient.createShader(rect);
    progressPaint.shader = shader;

    // Draw the progress arc
    final sweepAngle = 2 * 3.14159 * progress;
    canvas.drawArc(
      rect,
      -3.14159 / 2, // Start from top
      sweepAngle,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return true;
  }
}
