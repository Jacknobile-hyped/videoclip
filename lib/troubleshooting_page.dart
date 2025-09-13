import 'package:flutter/material.dart';
import 'contactsupport_page.dart';
import 'dart:ui'; // Added for ImageFilter
import 'dart:math' as math;

class TroubleshootingPage extends StatefulWidget {
  const TroubleshootingPage({super.key});

  @override
  State<TroubleshootingPage> createState() => _TroubleshootingPageState();
}

class _TroubleshootingPageState extends State<TroubleshootingPage> with TickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  final Map<String, bool> _expandedItems = {};
  
  // Topic dropdown variables
  bool _showTopicDropdown = false;
  late AnimationController _topicAnimationController;
  late Animation<double> _topicAnimation;
  String _selectedTopic = 'All Topics';

  final List<Map<String, dynamic>> _allIssues = [
    {
      'section': 'General App Issues',
      'items': [
        {
          'title': 'App Won\'t Open or Crashes',
          'solution': 'If the app doesn\'t open or crashes at startup:\n\n'
              '1. Make sure you have the latest version installed\n'
              '2. Restart your device\n'
              '3. Free up device storage space (at least 500MB free)\n'
              '4. Clear the app cache (Settings > Apps > VideoGen AI > Storage > Clear Cache)\n'
              '5. Uninstall and reinstall the app\n'
              '6. If the problem persists, check if your device OS is compatible (requires Android 6.0+ or iOS 13+)',
          'icon': Icons.phonelink_erase,
        },
        {
          'title': 'App is Slow or Freezing',
          'solution': 'If the app is running slowly or freezing:\n\n'
              '1. Close background apps to free up memory\n'
              '2. Check your internet connection speed (minimum 5Mbps recommended)\n'
              '3. Clear app cache and temporary files\n'
              '4. Restart your device\n'
              '5. Make sure you\'re using the latest app version\n'
              '6. If you\'re on a cellular connection, try connecting to WiFi instead',
          'icon': Icons.speed,
        },
        {
          'title': 'Data Not Loading',
          'solution': 'If your data or analytics aren\'t loading:\n\n'
              '1. Check your internet connection\n'
              '2. Pull down to refresh the screen\n'
              '3. Verify if the AI service is experiencing downtime\n'
              '4. Log out and log back in to refresh your authentication tokens\n'
              '5. Clear app cache\n'
              '6. Try disabling any VPN or proxy you might be using',
          'icon': Icons.data_usage,
        },
        {
          'title': 'High Battery Drain',
          'solution': 'If the app is consuming too much battery:\n\n'
              '1. Disable background refresh in app settings\n'
              '2. Reduce notification frequency\n'
              '3. Close the app when not in use instead of leaving it in the background\n'
              '4. Update to the latest version (battery optimizations are frequently improved)\n'
              '5. Check if your device battery settings have VideoGen AI set to "Optimized"',
          'icon': Icons.battery_alert,
        },
      ],
    },
    {
      'section': 'Authentication Issues',
      'items': [
        {
          'title': 'Registration Problems',
          'solution': 'If you can\'t register:\n\n'
              '1. Verify you have a stable internet connection\n'
              '2. Check if the email is already registered (try password recovery instead)\n'
              '3. Use a valid email and password (min. 8 characters, including a number and symbol)\n'
              '4. Make sure you\'re using a properly formatted email address\n'
              '5. If using social login, ensure your social accounts are active\n'
              '6. Try an alternative email provider if problems persist (some domains may be restricted)',
          'icon': Icons.app_registration,
        },
        {
          'title': 'Forgot Password',
          'solution': 'To reset your password:\n\n'
              '1. Click "Forgot Password?" on the login screen\n'
              '2. Enter the email address associated with your account\n'
              '3. Check all mailboxes (including spam/promotions folder) for the reset email\n'
              '4. The link in the email expires after 24 hours, so use it promptly\n'
              '5. If not received within 5 minutes, try the "Resend" option\n'
              '6. If the reset fails, contact support with your account email',
          'icon': Icons.lock_reset,
        },
        {
          'title': 'No Confirmation Email',
          'solution': 'If you haven\'t received the confirmation email:\n\n'
              '1. Check spam, promotions, and updates folders\n'
              '2. Verify you entered the email correctly during registration\n'
              '3. Add noreply@videogenai.com to your contacts or safe senders list\n'
              '4. Wait at least 15 minutes as email delivery can be delayed\n'
              '5. Try requesting a new confirmation email after 5 minutes\n'
              '6. If using a business or institutional email, check with your IT department if they block automated emails',
          'icon': Icons.mark_email_unread,
        },
        {
          'title': 'Login Session Expired',
          'solution': 'If you\'re frequently logged out or see "session expired":\n\n'
              '1. Check if you\'re using VideoGen AI on multiple devices (there\'s a limit of 3 active sessions)\n'
              '2. Make sure your device time and date are set correctly\n'
              '3. Clear browser cookies if using the web version\n'
              '4. Check if your account has been accessed from an unusual location (you may receive an email about this)\n'
              '5. For security, sessions expire after 30 days of inactivity\n'
              '6. Try changing your password if you suspect unauthorized access',
          'icon': Icons.timer_off,
        },
      ],
    },
    {
      'section': 'Video Processing Issues',
      'items': [
        {
          'title': 'YouTube URL Not Working',
          'solution': 'If the YouTube URL isn\'t being accepted:\n\n'
              '1. Ensure the URL is a valid YouTube video link\n'
              '2. Check if the video is public and not private or unlisted\n'
              '3. Verify the video is not age-restricted or region-blocked\n'
              '4. Make sure the video is not longer than 2 hours (processing limit)\n'
              '5. Try copying the URL directly from YouTube instead of using shortened links\n'
              '6. Some videos may be restricted due to copyright or content policies',
          'icon': Icons.link_off,
        },
        {
          'title': 'AI Analysis Taking Too Long',
          'solution': 'If the AI analysis is taking longer than expected:\n\n'
              '1. Longer videos (over 30 minutes) take more time to process\n'
              '2. Check your internet connection speed (minimum 10Mbps recommended)\n'
              '3. The AI service may be experiencing high demand - try again later\n'
              '4. Very complex videos with multiple speakers may take longer\n'
              '5. Ensure your device has sufficient battery and isn\'t in power saving mode\n'
              '6. If processing takes more than 30 minutes, contact support',
          'icon': Icons.hourglass_empty,
        },
        {
          'title': 'No Shorts Generated',
          'solution': 'If the AI doesn\'t generate any video shorts:\n\n'
              '1. The video may be too short (minimum 2 minutes recommended)\n'
              '2. Check if the video has clear audio and visual content\n'
              '3. Very low-quality videos may not be processable\n'
              '4. Videos with only music or static images may not generate shorts\n'
              '5. Try with a different video that has more dynamic content\n'
              '6. Ensure the video is not corrupted or incomplete',
          'icon': Icons.video_library_outlined,
        },
        {
          'title': 'Poor Quality Generated Shorts',
          'solution': 'If the generated shorts have poor quality:\n\n'
              '1. The original video quality affects the output\n'
              '2. Try with a higher resolution source video (1080p recommended)\n'
              '3. Ensure the original video has good audio quality\n'
              '4. Videos with background noise may produce lower quality results\n'
              '5. Check if the video has clear speech and visual elements\n'
              '6. Very fast-paced content may be harder to process optimally',
          'icon': Icons.high_quality,
        },
        {
          'title': 'Rendering Failed',
          'solution': 'If video rendering fails:\n\n'
              '1. Check your internet connection during rendering\n'
              '2. Ensure you have sufficient device storage space\n'
              '3. Try selecting a different preset or quality setting\n'
              '4. The rendering service may be temporarily unavailable\n'
              '5. Very long shorts may timeout during rendering\n'
              '6. Contact support if rendering consistently fails',
          'icon': Icons.error_outline,
        },
      ],
    },
    {
      'section': 'AI Features Issues',
      'items': [
        {
          'title': 'AI Not Finding Best Moments',
          'solution': 'If the AI doesn\'t select the best moments:\n\n'
              '1. The AI works best with clear speech and visual content\n'
              '2. Videos with multiple speakers may confuse the AI\n'
              '3. Very technical or specialized content may be harder to analyze\n'
              '4. Try with videos that have clear topics or themes\n'
              '5. The AI improves with more context - longer videos often work better\n'
              '6. Consider manually selecting specific time ranges for analysis',
          'icon': Icons.auto_awesome,
        },
        {
          'title': 'Subtitles Not Generated',
          'solution': 'If subtitles aren\'t being created:\n\n'
              '1. Ensure the video has clear, audible speech\n'
              '2. Videos in languages other than English may have limited support\n'
              '3. Very quiet or noisy audio may prevent subtitle generation\n'
              '4. Check if the video has sufficient speech content\n'
              '5. Try increasing the volume of the original video\n'
              '6. Some accents or speech patterns may be harder to process',
          'icon': Icons.subtitles,
        },
        {
          'title': 'Incorrect Subtitle Timing',
          'solution': 'If subtitles don\'t match the video timing:\n\n'
              '1. This can happen with very fast or slow speech\n'
              '2. Videos with background music may affect timing accuracy\n'
              '3. Try with videos that have clearer speech patterns\n'
              '4. The AI works best with natural speaking pace\n'
              '5. Very technical or specialized vocabulary may affect timing\n'
              '6. Consider manually adjusting subtitle timing if available',
          'icon': Icons.schedule,
        },
        {
          'title': 'AI Analysis Error',
          'solution': 'If you get an AI analysis error:\n\n'
              '1. Check your internet connection\n'
              '2. The AI service may be temporarily unavailable\n'
              '3. Try with a different video to test if the issue persists\n'
              '4. Very large video files may timeout during analysis\n'
              '5. Ensure the video format is supported (MP4, MOV, WEBM)\n'
              '6. Contact support if the error continues',
          'icon': Icons.psychology,
        },
      ],
    },
    {
      'section': 'Download & Export Issues',
      'items': [
        {
          'title': 'Video Download Failed',
          'solution': 'If video download fails:\n\n'
              '1. Check your internet connection\n'
              '2. Ensure you have sufficient device storage space\n'
              '3. Try downloading again after a few minutes\n'
              '4. Very large files may timeout - try with smaller quality settings\n'
              '5. Check if your device has download restrictions\n'
              '6. Try using WiFi instead of cellular data for large downloads',
          'icon': Icons.download,
        },
        {
          'title': 'Video Quality Issues After Download',
          'solution': 'If downloaded video has poor quality:\n\n'
              '1. Check the original video quality settings\n'
              '2. Try downloading in a different quality preset\n'
              '3. Ensure you\'re not using a very compressed format\n'
              '4. The download may have been interrupted - try again\n'
              '5. Check if your device supports the video format\n'
              '6. Try downloading to a different location',
          'icon': Icons.video_settings,
        },
        {
          'title': 'Export to Social Media Failed',
          'solution': 'If exporting to social media fails:\n\n'
              '1. Check if the video meets platform requirements (duration, size, format)\n'
              '2. Ensure you have proper permissions for the social media account\n'
              '3. Try exporting in a different format or quality\n'
              '4. Some platforms have specific video dimension requirements\n'
              '5. Check if the social media platform is experiencing issues\n'
              '6. Try exporting to a different platform first',
          'icon': Icons.share,
        },
      ],
    },
    {
      'section': 'Account & Credits Issues',
      'items': [
        {
          'title': 'Credits Not Updating',
          'solution': 'If your credits aren\'t updating:\n\n'
              '1. Refresh the app or log out and back in\n'
              '2. Credits may take a few minutes to update after purchase\n'
              '3. Check your internet connection\n'
              '4. Verify the purchase was successful in your account\n'
              '5. Contact support with your purchase receipt if credits don\'t appear\n'
              '6. Some payment methods may take longer to process',
          'icon': Icons.account_balance_wallet,
        },
        {
          'title': 'Premium Features Not Working',
          'solution': 'If premium features aren\'t accessible:\n\n'
              '1. Verify your subscription is active\n'
              '2. Log out and log back in to refresh your account status\n'
              '3. Check if your subscription has expired\n'
              '4. Ensure you\'re using the same account where you purchased premium\n'
              '5. Some features may take up to 24 hours to activate\n'
              '6. Contact support if premium features still don\'t work',
          'icon': Icons.star,
        },
        {
          'title': 'Account Data Not Syncing',
          'solution': 'If your account data isn\'t syncing across devices:\n\n'
              '1. Ensure you\'re logged in with the same account on all devices\n'
              '2. Check your internet connection on all devices\n'
              '3. Some data may take time to sync between devices\n'
              '4. Try logging out and back in on all devices\n'
              '5. Make sure all devices are using the latest app version\n'
              '6. Contact support if sync issues persist',
          'icon': Icons.sync,
        },
      ],
    },
    {
      'section': 'Performance & Optimization',
      'items': [
        {
          'title': 'App Running Slowly',
          'solution': 'If the app is running slowly:\n\n'
              '1. Close other apps to free up device memory\n'
              '2. Restart your device to clear memory\n'
              '3. Check if you have sufficient storage space (at least 1GB free)\n'
              '4. Update to the latest app version\n'
              '5. Clear app cache and temporary files\n'
              '6. Some older devices may have performance limitations',
          'icon': Icons.speed,
        },
        {
          'title': 'Video Processing Timeout',
          'solution': 'If video processing times out:\n\n'
              '1. Try with shorter videos (under 1 hour)\n'
              '2. Ensure stable internet connection throughout processing\n'
              '3. Close other apps to free up device resources\n'
              '4. Try processing during off-peak hours\n'
              '5. Very complex videos may require multiple attempts\n'
              '6. Contact support if timeouts persist',
          'icon': Icons.timer_off,
        },
        {
          'title': 'Memory Issues',
          'solution': 'If you experience memory-related issues:\n\n'
              '1. Close other apps before using VideoGen AI\n'
              '2. Restart your device to clear memory\n'
              '3. Ensure at least 2GB of free storage space\n'
              '4. Avoid processing multiple videos simultaneously\n'
              '5. Some very large videos may require more memory\n'
              '6. Consider using a device with more RAM for better performance',
          'icon': Icons.memory,
        },
      ],
    },
  ];

  List<Map<String, dynamic>> get _filteredIssues {
    List<Map<String, dynamic>> filteredByTopic = _allIssues;
    
    // Filter by topic if not "All Topics"
    if (_selectedTopic != 'All Topics') {
      filteredByTopic = _allIssues.where((section) {
        return section['section'] == _selectedTopic;
      }).toList();
    }
    
    // Filter by search query
    if (_searchQuery.isEmpty) {
      return filteredByTopic;
    }

    final query = _searchQuery.toLowerCase();
    return filteredByTopic.map((section) {
      final filteredItems = (section['items'] as List).where((item) {
        final title = (item['title'] as String).toLowerCase();
        final solution = (item['solution'] as String).toLowerCase();
        return title.contains(query) || solution.contains(query);
      }).toList();

      if (filteredItems.isEmpty) {
        return null;
      }

      return {
        'section': section['section'],
        'items': filteredItems,
      };
    }).whereType<Map<String, dynamic>>().toList();
  }

  @override
  void initState() {
    super.initState();
    
    // Initialize topic dropdown animation
    _topicAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _topicAnimation = CurvedAnimation(
      parent: _topicAnimationController,
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _topicAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: null,
      body: Stack(
        children: [
          // Animated Background
          _buildAnimatedBackground(),
          
          // Floating Particles
          ...List.generate(20, (index) => _buildFloatingParticle(index)),
          
          // Main content area
          SafeArea(
            child: _filteredIssues.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.search_off,
                          size: 64,
                          color: Colors.white.withOpacity(0.5),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No results found',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white.withOpacity(0.7),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Try different keywords',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.white.withOpacity(0.5),
                          ),
                        ),
                      ],
                    ),
                  )
                : Scrollbar(
                    thumbVisibility: true,
                    trackVisibility: true,
                    thickness: 6,
                    radius: const Radius.circular(10),
                    child: ListView(
                      padding: EdgeInsets.only(
                        top: 100 + MediaQuery.of(context).size.height * 0.06,
                        left: 20, 
                        right: 20, 
                        bottom: 10
                      ),
                      children: [
                        _buildTopicDropdown(),
                        SizedBox(height: 30),
                        ..._filteredIssues.expand((section) => [
                              _buildIssueSection(
                                theme,
                                section['section'] as String,
                                _buildSectionItems(
                                  theme, 
                                  section['section'] as String,
                                  section['items'] as List,
                                ),
                              ),
                              const SizedBox(height: 24),
                            ]),
                        _buildContactSupport(theme),
                      ],
                    ),
                  ),
          ),
          
          // Floating header with search bar
          Positioned(
            top: MediaQuery.of(context).size.height * 0.13 + 10,
            left: 0,
            right: 0,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Search bar with glass effect
                  ClipRRect(
                    borderRadius: BorderRadius.circular(25),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                      child: Container(
                        height: 42,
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
                        child: TextField(
                          controller: _searchController,
                          onChanged: (value) {
                            setState(() {
                              _searchQuery = value;
                            });
                          },
                          decoration: InputDecoration(
                            hintText: 'Search for solutions...',
                            hintStyle: TextStyle(
                              color: Colors.white.withOpacity(0.6),
                              fontSize: 13,
                            ),
                            prefixIcon: Icon(
                              Icons.search,
                              color: const Color(0xFF667eea),
                              size: 18,
                            ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 0,
                            ),
                            suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  iconSize: 16,
                                  padding: EdgeInsets.zero,
                                  icon: const Icon(Icons.clear, size: 16),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {
                                      _searchQuery = '';
                                    });
                                  },
                                  color: Colors.white.withOpacity(0.6),
                                )
                              : null,
                            isDense: true,
                            isCollapsed: false,
                            alignLabelWithHint: true,
                          ),
                          textAlignVertical: TextAlignVertical.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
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
              child: _buildHeader(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.arrow_back,
                      color: Colors.white,
                      size: 24,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                  ShaderMask(
                    shaderCallback: (Rect bounds) {
                      return LinearGradient(
                        colors: [
                          Color(0xFF667eea),
                          Color(0xFF764ba2),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        transform: GradientRotation(135 * 3.14159 / 180),
                      ).createShader(bounds);
                    },
                    child: Text(
                      'Troubleshooting',
                      style: TextStyle(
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContactSupport(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF667eea).withOpacity(0.1),
            Color(0xFF764ba2).withOpacity(0.1),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          transform: GradientRotation(135 * 3.14159 / 180),
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ShaderMask(
                shaderCallback: (Rect bounds) {
                  return LinearGradient(
                    colors: [
                      Color(0xFF667eea),
                      Color(0xFF764ba2),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    transform: GradientRotation(135 * 3.14159 / 180),
                  ).createShader(bounds);
                },
                child: Icon(
                  Icons.support_agent,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              ShaderMask(
                shaderCallback: (Rect bounds) {
                  return LinearGradient(
                    colors: [
                      Color(0xFF667eea),
                      Color(0xFF764ba2),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    transform: GradientRotation(135 * 3.14159 / 180),
                  ).createShader(bounds);
                },
                child: Text(
                  'Still Need Help?',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Our support team is available to help you with any issues.',
            style: TextStyle(
              color: Colors.white.withOpacity(0.7),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF667eea),
                  Color(0xFF764ba2),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                transform: GradientRotation(135 * 3.14159 / 180),
              ),
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Color(0xFF667eea).withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const ContactSupportPage(),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  child: const Text(
                    'Contact Support',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIssueSection(ThemeData theme, String title, List<Widget> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Center(
          child: ShaderMask(
            shaderCallback: (Rect bounds) {
              return LinearGradient(
                colors: [
                  Color(0xFF667eea),
                  Color(0xFF764ba2),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                transform: GradientRotation(135 * 3.14159 / 180),
              ).createShader(bounds);
            },
            child: Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.white,
                fontSize: 18,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        const SizedBox(height: 16),
        ...items,
      ],
    );
  }

  Widget _buildIssueItem(ThemeData theme, String title, String solution, IconData icon) {
    final isExpanded = _expandedItems[title] ?? false;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            setState(() {
              _expandedItems[title] = !isExpanded;
            });
          },
          borderRadius: BorderRadius.circular(25),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF667eea).withOpacity(0.3),
                            blurRadius: 8,
                            spreadRadius: 0,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        icon,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: isExpanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 300),
                      child: Icon(
                        Icons.keyboard_arrow_down,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                  ],
                ),
                AnimatedCrossFade(
                  firstChild: const SizedBox.shrink(),
                  secondChild: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 16),
                      Text(
                        solution,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                  crossFadeState: isExpanded 
                      ? CrossFadeState.showSecond 
                      : CrossFadeState.showFirst,
                  duration: const Duration(milliseconds: 300),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildSectionItems(ThemeData theme, String sectionTitle, List<dynamic> items) {
    return items.map((item) => _buildIssueItem(
      theme,
      item['title'],
      item['solution'],
      item['icon'],
    )).toList();
  }

  // Topic dropdown widget
  Widget _buildTopicDropdown() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 7, vertical: 0),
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
          child: Column(
            children: [
              InkWell(
                onTap: () {
                  setState(() {
                    _showTopicDropdown = !_showTopicDropdown;
                    if (_showTopicDropdown) {
                      _topicAnimationController.forward();
                    } else {
                      _topicAnimationController.reverse();
                    }
                  });
                },
                borderRadius: BorderRadius.circular(25),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Icon(
                              Icons.category,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                          SizedBox(width: 10),
                          Text(
                            _selectedTopic,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                      AnimatedIcon(
                        icon: AnimatedIcons.menu_close,
                        progress: _topicAnimation,
                        color: const Color(0xFF667eea),
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              SizeTransition(
                sizeFactor: _topicAnimation,
                child: Container(
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: Colors.white.withOpacity(0.1),
                        width: 1.2,
                      ),
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildTopicOption('All Topics'),
                      _buildTopicOption('General App Issues'),
                      _buildTopicOption('Authentication Issues'),
                      _buildTopicOption('Video Processing Issues'),
                      _buildTopicOption('AI Features Issues'),
                      _buildTopicOption('Download & Export Issues'),
                      _buildTopicOption('Account & Credits Issues'),
                      _buildTopicOption('Performance & Optimization'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopicOption(String topic) {
    final isSelected = _selectedTopic == topic;
    
    return InkWell(
      onTap: () {
        setState(() {
          _selectedTopic = topic;
          _showTopicDropdown = false;
          _topicAnimationController.reverse();
        });
      },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.transparent,
          border: Border(
            bottom: BorderSide(
              color: Colors.white.withOpacity(0.05),
              width: 1,
            ),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: isSelected 
                    ? const Color(0xFF667eea).withOpacity(0.2)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(
                _getTopicIcon(topic),
                size: 16,
                color: isSelected 
                    ? const Color(0xFF667eea)
                    : Colors.white.withOpacity(0.6),
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                topic,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  color: isSelected 
                      ? const Color(0xFF667eea)
                      : Colors.white.withOpacity(0.8),
                  fontSize: 14,
                ),
              ),
            ),
            if (isSelected)
              Icon(
                Icons.check,
                size: 18,
                color: const Color(0xFF667eea),
              ),
          ],
        ),
      ),
    );
  }

  IconData _getTopicIcon(String topic) {
    switch (topic) {
      case 'All Topics':
        return Icons.all_inclusive;
      case 'General App Issues':
        return Icons.phone_android;
      case 'Authentication Issues':
        return Icons.security;
      case 'Video Processing Issues':
        return Icons.video_library;
      case 'AI Features Issues':
        return Icons.auto_awesome;
      case 'Download & Export Issues':
        return Icons.download;
      case 'Account & Credits Issues':
        return Icons.account_balance_wallet;
      case 'Performance & Optimization':
        return Icons.speed;
      default:
        return Icons.category;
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
        animation: _topicAnimationController,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(0, -_topicAnimationController.value * speed * 100),
            child: Transform.rotate(
              angle: _topicAnimationController.value * 0.002 * (index + 1),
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
        animation: _topicAnimationController,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(0, -_topicAnimationController.value * speed * 100),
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
