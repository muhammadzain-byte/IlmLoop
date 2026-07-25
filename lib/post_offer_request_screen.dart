import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'services/client_contracts.dart';

class PostOfferRequestScreen extends StatefulWidget {
  const PostOfferRequestScreen({super.key});

  @override
  State<PostOfferRequestScreen> createState() => _PostOfferRequestScreenState();
}

class _PostOfferRequestScreenState extends State<PostOfferRequestScreen>
    with AutomaticKeepAliveClientMixin, TickerProviderStateMixin {
  // Tab Controller for Offer/Request tabs
  late TabController _tabController;

  // Form keys for both tabs
  final _offerFormKey = GlobalKey<FormState>();

  // Controllers for Offer form
  final _offerTitleController = TextEditingController();
  final _offerDescController = TextEditingController();
  final _offerDurationController = TextEditingController();
  final _offerLocationController = TextEditingController();

  // Controllers for Request form
  final _requestTitleController = TextEditingController();
  final _requestDescController = TextEditingController();
  final _requestDurationController = TextEditingController();
  final _requestLocationController = TextEditingController();

  // Note: Exchange skill data comes from offer form (no separate controllers needed)

  // Dropdown values for Offer
  String? _offerSelectedCategory;
  String? _offerSelectedMode;
  String? _offerSelectedLevel;

  // Dropdown values for Request
  String? _requestSelectedCategory;
  String? _requestSelectedMode;
  String? _requestSelectedLevel;

  // Loading and animation states
  bool _isLoading = false;
  late AnimationController _loadingAnimationController;
  late Animation<double> _loadingAnimation;

  // Skill categories as specified in requirements
  final List<String> _categories = [
    'Art',
    'Music',
    'Coding',
    'Language',
    'Math',
    'Science',
    'Business',
    'Writing',
    'Photography',
    'Cooking',
    'Sports',
    'Other',
  ];

  final List<String> _modes = ['Online', 'In-person', 'Hybrid'];
  final List<String> _levels = ['Beginner', 'Intermediate', 'Expert'];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadingAnimationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    _loadingAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _loadingAnimationController,
        curve: Curves.easeInOut,
      ),
    );

    // Add listeners to update form completion status
    _addFormListeners();
  }

  void _addFormListeners() {
    // Offer form listeners
    _offerTitleController.addListener(_updateFormStatus);
    _offerDescController.addListener(_updateFormStatus);
    _offerDurationController.addListener(_updateFormStatus);
    _offerLocationController.addListener(_updateFormStatus);

    // Request form listeners
    _requestTitleController.addListener(_updateFormStatus);
    _requestDescController.addListener(_updateFormStatus);
    _requestDurationController.addListener(_updateFormStatus);
    _requestLocationController.addListener(_updateFormStatus);

    // Note: Exchange skill data comes from offer form, so no separate listeners needed
  }

  void _updateFormStatus() {
    if (mounted) {
      setState(() {
        // This will trigger a rebuild and update the tab indicators
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _loadingAnimationController.dispose();

    // Dispose Offer controllers
    _offerTitleController.dispose();
    _offerDescController.dispose();
    _offerDurationController.dispose();
    _offerLocationController.dispose();

    // Dispose Request controllers
    _requestTitleController.dispose();
    _requestDescController.dispose();
    _requestDurationController.dispose();
    _requestLocationController.dispose();

    // Note: No separate exchange controllers to dispose

    super.dispose();
  }

  void _showSnackbar(String message, [Color? color]) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color ?? Colors.deepPurple,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // Validation functions
  String? _validateTitle(String? value) {
    final title = value?.trim() ?? '';
    if (title.isEmpty) {
      return 'Title is required';
    }
    if (title.runes.length < 3) {
      return 'Title must be at least 3 characters';
    }
    if (title.runes.length > 120) {
      return 'Title must be 120 characters or fewer';
    }
    return null;
  }

  String? _validateDescription(String? value) {
    final description = value?.trim() ?? '';
    if (description.isEmpty) {
      return 'Description is required';
    }
    if (description.runes.length > 2000) {
      return 'Description must be 2,000 characters or fewer';
    }
    return null;
  }

  String? _validateDuration(String? value) {
    final duration = value?.trim() ?? '';
    if (duration.isEmpty) {
      return 'Duration is required';
    }
    if (duration.runes.length > 100) {
      return 'Duration must be 100 characters or fewer';
    }
    // Check if it contains a number and unit
    final regex = RegExp(
      r'^\d+\s*(hour|hours|week|weeks|day|days|minute|minutes)$',
      caseSensitive: false,
    );
    if (!regex.hasMatch(duration)) {
      return 'Format: "2 hours" or "3 weeks"';
    }
    return null;
  }

  String? _validateLocation(String? value) {
    final location = value?.trim() ?? '';
    if (location.isEmpty) {
      return 'Location is required';
    }
    if (location.runes.length > 200) {
      return 'Location must be 200 characters or fewer';
    }
    return null;
  }

  String? _validateDropdown(String? value, String fieldName) {
    if (value == null) {
      return '$fieldName is required';
    }
    return null;
  }

  // Check if both forms are complete
  bool _areBothFormsComplete() {
    return _checkOfferFormComplete() && _checkRequestFormComplete();
  }

  bool _checkOfferFormComplete() {
    final isComplete =
        _offerTitleController.text.trim().isNotEmpty &&
        _offerDescController.text.trim().isNotEmpty &&
        _offerDurationController.text.trim().isNotEmpty &&
        _offerLocationController.text.trim().isNotEmpty &&
        _offerSelectedCategory != null &&
        _offerSelectedMode != null &&
        _offerSelectedLevel != null;

    return isComplete;
  }

  bool _checkRequestFormComplete() {
    final isComplete =
        _requestTitleController.text.trim().isNotEmpty &&
        _requestDescController.text.trim().isNotEmpty &&
        _requestDurationController.text.trim().isNotEmpty &&
        _requestLocationController.text.trim().isNotEmpty &&
        _requestSelectedCategory != null &&
        _requestSelectedMode != null &&
        _requestSelectedLevel != null;

    return isComplete;
  }

  // Unified submit function for skill exchange
  Future<void> _submitSkillExchange() async {
    if (!_offerFormKey.currentState!.validate()) {
      return;
    }

    // Check if both forms are complete (mandatory for skill barter)
    if (!_areBothFormsComplete()) {
      _showSnackbar(
        'Please complete both "I Can Teach" and "I Want to Learn" sections for fair skill exchange',
        Colors.orange,
      );
      return;
    }

    // Submit both offer and request as a skill exchange
    await _submitBothToFirestore();
  }

  // Submit both offer and request as a unified skill exchange
  Future<void> _submitBothToFirestore() async {
    // Prevent multiple submissions
    if (_isLoading) {
      return;
    }

    if (mounted) {
      setState(() {
        _isLoading = true;
        _loadingAnimationController.repeat();
      });
    }

    try {
      if (FirebaseAuth.instance.currentUser == null) {
        _showSnackbar('Please sign in before posting a skill.', Colors.red);
        return;
      }

      await _submitExchangeToFirestore();

      _showSnackbar(
        '🎉 Skill Exchange Posted Successfully! Both your offer and request are now live.',
        Colors.green,
      );

      // Reset both forms after successful submission
      _resetBothForms();

      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/home');
      }
    } catch (_) {
      _showSnackbar('Failed to submit the skill exchange.', Colors.red);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
        _loadingAnimationController.stop();
        _loadingAnimationController.reset();
      }
    }
  }

  void _resetBothForms() {
    _resetForm(true); // Reset offer form
    _resetForm(false); // Reset request form
  }

  Future<void> _submitExchangeToFirestore() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Authentication required.');
    }

    final firestore = FirebaseFirestore.instance;
    final exchangeId = firestore.collection('skills').doc().id;
    final documentIds = SkillExchangeDocumentIds.fromExchangeId(exchangeId);
    final serverTimestamp = FieldValue.serverTimestamp();
    final userName = safeDisplayName(user.displayName);

    final offerData = <String, dynamic>{
      'type': 'offer',
      'title': _offerTitleController.text.trim(),
      'description': _offerDescController.text.trim(),
      'category': _offerSelectedCategory ?? '',
      'duration': _offerDurationController.text.trim(),
      'location': _offerLocationController.text.trim(),
      'mode': _offerSelectedMode ?? '',
      'experienceLevel': _offerSelectedLevel ?? '',
      'userId': user.uid,
      'userName': userName,
      'exchangeId': exchangeId,
      'timestamp': serverTimestamp,
    };
    final requestData = <String, dynamic>{
      'type': 'request',
      'title': _requestTitleController.text.trim(),
      'description': _requestDescController.text.trim(),
      'category': _requestSelectedCategory ?? '',
      'duration': _requestDurationController.text.trim(),
      'location': _requestLocationController.text.trim(),
      'mode': _requestSelectedMode ?? '',
      'experienceLevel': _requestSelectedLevel ?? '',
      'userId': user.uid,
      'userName': userName,
      'exchangeId': exchangeId,
      'timestamp': serverTimestamp,
      'exchangeSkill': offerData['title'],
      'exchangeDescription': offerData['description'],
      'exchangeCategory': offerData['category'],
    };

    final batch = firestore.batch();
    batch.set(
      firestore.collection('skills').doc(documentIds.offerId),
      offerData,
    );
    batch.set(
      firestore.collection('skills').doc(documentIds.requestId),
      requestData,
    );
    await batch.commit();
  }

  void _resetForm(bool isOffer) {
    if (isOffer) {
      _offerTitleController.clear();
      _offerDescController.clear();
      _offerDurationController.clear();
      _offerLocationController.clear();
      if (mounted) {
        setState(() {
          _offerSelectedCategory = null;
          _offerSelectedMode = null;
          _offerSelectedLevel = null;
        });
      }
    } else {
      _requestTitleController.clear();
      _requestDescController.clear();
      _requestDurationController.clear();
      _requestLocationController.clear();
      if (mounted) {
        setState(() {
          _requestSelectedCategory = null;
          _requestSelectedMode = null;
          _requestSelectedLevel = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor:
          isDarkMode ? const Color(0xFF121212) : const Color(0xFFFAFAFA),
      appBar: AppBar(
        title: const Text('Post Skill'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,
      ),
      body: _isLoading ? _buildLoadingOverlay() : _buildUnifiedForm(isDarkMode),
    );
  }

  Widget _buildLoadingOverlay() {
    return Container(
      color: Colors.black54,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedBuilder(
              animation: _loadingAnimation,
              builder: (context, child) {
                return Transform.scale(
                  scale: 0.8 + (_loadingAnimation.value * 0.4),
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Colors.deepPurple,
                    ),
                    strokeWidth: 4,
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
            const Text(
              'Posting your skill...',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnifiedForm(bool isDarkMode) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _offerFormKey, // Use one form key for validation
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header banner
            _buildSkillExchangeBanner(isDarkMode),
            const SizedBox(height: 24),

            // I CAN TEACH SECTION
            _buildSectionHeader(
              'I Can Teach',
              Icons.school,
              Colors.green,
              isDarkMode,
            ),
            const SizedBox(height: 16),
            _buildFormField(
              controller: _offerTitleController,
              label: 'Skill Title',
              hint: 'e.g., "Python Programming"',
              icon: Icons.title,
              validator: _validateTitle,
              isDarkMode: isDarkMode,
            ),
            const SizedBox(height: 16),
            _buildFormField(
              controller: _offerDescController,
              label: 'Description',
              hint: 'Describe what you can teach...',
              icon: Icons.description,
              validator: _validateDescription,
              isDarkMode: isDarkMode,
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildDropdownField(
                    value: _offerSelectedCategory,
                    label: 'Category',
                    icon: Icons.category,
                    items: _categories,
                    onChanged:
                        (value) =>
                            setState(() => _offerSelectedCategory = value),
                    validator: (value) => _validateDropdown(value, 'Category'),
                    isDarkMode: isDarkMode,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildFormField(
                    controller: _offerDurationController,
                    label: 'Duration',
                    hint: 'e.g., "2 hours"',
                    icon: Icons.access_time,
                    validator: _validateDuration,
                    isDarkMode: isDarkMode,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildDropdownField(
                    value: _offerSelectedMode,
                    label: 'Mode',
                    icon: Icons.location_on,
                    items: _modes,
                    onChanged:
                        (value) => setState(() => _offerSelectedMode = value),
                    validator: (value) => _validateDropdown(value, 'Mode'),
                    isDarkMode: isDarkMode,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildDropdownField(
                    value: _offerSelectedLevel,
                    label: 'Experience Level',

                    icon: Icons.star,
                    items: _levels,
                    onChanged:
                        (value) => setState(() => _offerSelectedLevel = value),
                    validator:
                        (value) => _validateDropdown(value, 'Experience Level'),
                    isDarkMode: isDarkMode,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildFormField(
              controller: _offerLocationController,
              label: 'Location',
              hint: 'e.g., "Online" or "New York"',
              icon: Icons.place,
              validator: _validateLocation,
              isDarkMode: isDarkMode,
            ),

            const SizedBox(height: 32),
            Divider(color: Colors.grey.shade300, thickness: 2),
            const SizedBox(height: 32),

            // I WANT TO LEARN SECTION
            _buildSectionHeader(
              'I Want to Learn',
              Icons.lightbulb_outline,
              Colors.blue,
              isDarkMode,
            ),
            const SizedBox(height: 16),
            _buildFormField(
              controller: _requestTitleController,
              label: 'Skill Title',
              hint: 'e.g., "Web Design"',
              icon: Icons.title,
              validator: _validateTitle,
              isDarkMode: isDarkMode,
            ),
            const SizedBox(height: 16),
            _buildFormField(
              controller: _requestDescController,
              label: 'Description',
              hint: 'Describe what you want to learn...',
              icon: Icons.description,
              validator: _validateDescription,
              isDarkMode: isDarkMode,
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildDropdownField(
                    value: _requestSelectedCategory,
                    label: 'Category',

                    icon: Icons.category,
                    items: _categories,
                    onChanged:
                        (value) =>
                            setState(() => _requestSelectedCategory = value),
                    validator: (value) => _validateDropdown(value, 'Category'),
                    isDarkMode: isDarkMode,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildFormField(
                    controller: _requestDurationController,
                    label: 'Duration',
                    hint: 'e.g., "1 hour"',
                    icon: Icons.access_time,
                    validator: _validateDuration,
                    isDarkMode: isDarkMode,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildDropdownField(
                    value: _requestSelectedMode,
                    label: 'Mode',

                    icon: Icons.location_on,
                    items: _modes,
                    onChanged:
                        (value) => setState(() => _requestSelectedMode = value),
                    validator: (value) => _validateDropdown(value, 'Mode'),
                    isDarkMode: isDarkMode,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildDropdownField(
                    value: _requestSelectedLevel,
                    label: 'Experience Level',

                    icon: Icons.star,
                    items: _levels,
                    onChanged:
                        (value) =>
                            setState(() => _requestSelectedLevel = value),
                    validator:
                        (value) => _validateDropdown(value, 'Experience Level'),
                    isDarkMode: isDarkMode,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildFormField(
              controller: _requestLocationController,
              label: 'Location',
              hint: 'e.g., "Online" or "New York"',
              icon: Icons.place,
              validator: _validateLocation,
              isDarkMode: isDarkMode,
            ),

            const SizedBox(height: 40),

            // SINGLE SUBMIT BUTTON
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Post Skill Exchange'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  foregroundColor: Colors.white,
                  textStyle: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed:
                    _isLoading
                        ? null
                        : () {
                          _submitSkillExchange();
                        },
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildSkillExchangeBanner(bool isDarkMode) {
    final bothComplete = _areBothFormsComplete();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors:
              bothComplete
                  ? [Colors.green.shade400, Colors.green.shade600]
                  : [Colors.deepPurple.shade400, Colors.deepPurple.shade600],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(
            bothComplete ? Icons.check_circle : Icons.swap_horiz,
            color: Colors.white,
            size: 32,
          ),
          const SizedBox(height: 12),
          Text(
            bothComplete
                ? '✅ Ready to Exchange Skills!'
                : '🔄 Skill Barter Exchange',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            bothComplete
                ? 'Both sections completed. You can now post your skill exchange.'
                : 'Fill both sections to create a fair skill exchange. Teach something, learn something!',
            style: const TextStyle(color: Colors.white70, fontSize: 14),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(
    String title,
    IconData icon,
    Color color,
    bool isDarkMode,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 2),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isDarkMode ? Colors.white : Colors.black87,
                  ),
                ),
                Text(
                  title.contains('Teach')
                      ? 'Share your expertise with others'
                      : 'What would you like to learn?',
                  style: TextStyle(
                    fontSize: 14,
                    color:
                        isDarkMode
                            ? Colors.grey.shade300
                            : Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required String? Function(String?) validator,
    required bool isDarkMode,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      validator: validator,
      style: TextStyle(color: isDarkMode ? Colors.white : Colors.black87),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: Colors.deepPurple),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.deepPurple, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red, width: 2),
        ),
        filled: true,
        fillColor: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade50,
        labelStyle: TextStyle(
          color: isDarkMode ? Colors.grey.shade300 : Colors.grey.shade700,
        ),
        hintStyle: TextStyle(
          color: isDarkMode ? Colors.grey.shade400 : Colors.grey.shade500,
        ),
      ),
    );
  }

  Widget _buildDropdownField({
    required String? value,
    required List<String> items,
    required String label,
    required IconData icon,
    required void Function(String?) onChanged,
    required String? Function(String?) validator,
    required bool isDarkMode,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      items:
          items
              .map((item) => DropdownMenuItem(value: item, child: Text(item)))
              .toList(),
      onChanged: onChanged,
      validator: validator,
      style: TextStyle(color: isDarkMode ? Colors.white : Colors.black87),
      dropdownColor: isDarkMode ? Colors.grey.shade800 : Colors.white,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.deepPurple),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.deepPurple, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red, width: 2),
        ),
        filled: true,
        fillColor: isDarkMode ? Colors.grey.shade800 : Colors.grey.shade50,
        labelStyle: TextStyle(
          color: isDarkMode ? Colors.grey.shade300 : Colors.grey.shade700,
        ),
      ),
    );
  }
}
