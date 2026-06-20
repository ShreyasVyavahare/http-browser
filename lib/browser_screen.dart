import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'history_screen.dart';
import 'bookmarks_screen.dart';

class BrowserScreen extends StatefulWidget {
  const BrowserScreen({super.key});

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen>
    with TickerProviderStateMixin {
  InAppWebViewController? _webViewController;
  final TextEditingController _urlController = TextEditingController();
  final FocusNode _urlFocusNode = FocusNode();

  bool _isLoading = false;
  double _loadingProgress = 0;
  bool _canGoBack = false;
  bool _canGoForward = false;
  bool _isSecure = false;
  String _currentUrl = '';
  String _pageTitle = 'New Tab';
  bool _showUrlBar = true;
  double _lastScrollY = 0;
  bool _isMenuOpen = false;

  List<String> _history = [];
  List<Map<String, String>> _bookmarks = [];

  late AnimationController _menuAnimController;
  late Animation<double> _menuAnim;

  // Full HTTP + camera + mixed content WebView settings
  final InAppWebViewSettings _webViewSettings = InAppWebViewSettings(
    // Allow HTTP (cleartext) traffic
    allowsInlineMediaPlayback: true,
    mixedContentMode: MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW,
    // Camera & media
    mediaPlaybackRequiresUserGesture: false,
    allowContentAccess: true,
    allowFileAccess: true,
    allowFileAccessFromFileURLs: true,
    allowUniversalAccessFromFileURLs: true,
    // Geolocation
    geolocationEnabled: true,
    // Allow insecure connections
    clearCache: false,
    cacheMode: CacheMode.LOAD_DEFAULT,
    // JavaScript
    javaScriptEnabled: true,
    javaScriptCanOpenWindowsAutomatically: true,
    // DOM storage
    domStorageEnabled: true,
    databaseEnabled: true,
    // User agent - modern Chrome
    userAgent:
        'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
    // Disable safe browsing to allow all HTTP
    safeBrowsingEnabled: false,
    // Support for older/insecure sites
    supportZoom: true,
    builtInZoomControls: true,
    displayZoomControls: false,
    verticalScrollBarEnabled: false,
    horizontalScrollBarEnabled: false,
    // Transparent background
    transparentBackground: false,
  );

  @override
  void initState() {
    super.initState();
    _menuAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _menuAnim = CurvedAnimation(
      parent: _menuAnimController,
      curve: Curves.easeOut,
    );
    _loadSavedData();
  }

  @override
  void dispose() {
    _urlController.dispose();
    _urlFocusNode.dispose();
    _menuAnimController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _history = prefs.getStringList('history') ?? [];
      final bookmarkKeys = prefs.getStringList('bookmark_keys') ?? [];
      _bookmarks = bookmarkKeys.map((key) {
        return {
          'title': prefs.getString('bookmark_title_$key') ?? key,
          'url': key,
        };
      }).toList();
    });
  }

  Future<void> _saveHistory(String url) async {
    final prefs = await SharedPreferences.getInstance();
    _history.remove(url);
    _history.insert(0, url);
    if (_history.length > 100) _history = _history.sublist(0, 100);
    await prefs.setStringList('history', _history);
  }

  String _normalizeUrl(String input) {
    input = input.trim();
    if (input.isEmpty) return 'about:blank';

    // If it looks like a search query
    if (!input.contains('.') ||
        input.contains(' ') ||
        (!input.startsWith('http') && !input.startsWith('about'))) {
      final query = Uri.encodeComponent(input);
      return 'https://www.google.com/search?q=$query';
    }

    // Add scheme if missing
    if (!input.startsWith('http://') &&
        !input.startsWith('https://') &&
        !input.startsWith('about:')) {
      // Default to http for IP addresses, https for domains
      final isIp = RegExp(r'^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}').hasMatch(input);
      input = isIp ? 'http://$input' : 'https://$input';
    }

    return input;
  }

  void _navigateTo(String url) {
    final normalizedUrl = _normalizeUrl(url);
    _webViewController?.loadUrl(
      urlRequest: URLRequest(url: WebUri(normalizedUrl)),
    );
    _urlFocusNode.unfocus();
  }

  void _toggleMenu() {
    setState(() => _isMenuOpen = !_isMenuOpen);
    if (_isMenuOpen) {
      _menuAnimController.forward();
    } else {
      _menuAnimController.reverse();
    }
  }

  Future<void> _addBookmark() async {
    final prefs = await SharedPreferences.getInstance();
    final url = _currentUrl;
    final title = _pageTitle;

    if (url.isEmpty || url == 'about:blank') return;

    final keys = prefs.getStringList('bookmark_keys') ?? [];
    if (!keys.contains(url)) {
      keys.add(url);
      await prefs.setStringList('bookmark_keys', keys);
      await prefs.setString('bookmark_title_$url', title);
    }

    await _loadSavedData();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Bookmark added'),
          backgroundColor: const Color(0xFF16213E),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1A),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _buildTopBar(),
                _buildProgressBar(),
                Expanded(child: _buildWebView()),
                _buildBottomBar(),
              ],
            ),
            if (_isMenuOpen) _buildMenuOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF16213E),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Security indicator
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            child: Icon(
              _isSecure ? Icons.lock_rounded : Icons.lock_open_rounded,
              size: 16,
              color: _isSecure
                  ? const Color(0xFF4CAF50)
                  : const Color(0xFFFF9800),
            ),
          ),
          // URL bar
          Expanded(
            child: GestureDetector(
              onTap: () {
                _urlController.selection = TextSelection(
                  baseOffset: 0,
                  extentOffset: _urlController.text.length,
                );
                _urlFocusNode.requestFocus();
              },
              child: Container(
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFF0F0F1A),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: _urlFocusNode.hasFocus
                        ? const Color(0xFF4F8EF7)
                        : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: TextField(
                  controller: _urlController,
                  focusNode: _urlFocusNode,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontFamily: 'monospace',
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search or enter address',
                    hintStyle: TextStyle(
                      color: Colors.white.withOpacity(0.4),
                      fontSize: 13,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    suffixIcon: _urlController.text.isNotEmpty
                        ? GestureDetector(
                            onTap: () {
                              _urlController.clear();
                              _urlFocusNode.requestFocus();
                            },
                            child: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: Colors.white.withOpacity(0.5),
                            ),
                          )
                        : null,
                  ),
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.go,
                  autocorrect: false,
                  onSubmitted: _navigateTo,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
          ),
          // Reload / Stop button
          GestureDetector(
            onTap: () {
              if (_isLoading) {
                _webViewController?.stopLoading();
              } else {
                _webViewController?.reload();
              }
            },
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  _isLoading ? Icons.close_rounded : Icons.refresh_rounded,
                  key: ValueKey(_isLoading),
                  size: 20,
                  color: Colors.white70,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressBar() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: _isLoading ? 2 : 0,
      child: LinearProgressIndicator(
        value: _loadingProgress,
        backgroundColor: Colors.transparent,
        valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF4F8EF7)),
        minHeight: 2,
      ),
    );
  }

  Widget _buildWebView() {
    return InAppWebView(
      initialUrlRequest: URLRequest(
        url: WebUri('about:blank'),
      ),
      initialSettings: _webViewSettings,
      onWebViewCreated: (controller) {
        _webViewController = controller;
      },
      // Handle permission requests (camera, mic, location)
      onPermissionRequest: (controller, request) async {
        // Auto-grant all permissions
        return PermissionResponse(
          resources: request.resources,
          action: PermissionResponseAction.GRANT,
        );
      },
      // Handle geolocation
      onGeolocationPermissionsShowPrompt: (controller, origin) async {
        return GeolocationPermissionShowPromptResponse(
          origin: origin,
          allow: true,
          retain: true,
        );
      },
      onLoadStart: (controller, url) {
        final urlStr = url?.toString() ?? '';
        setState(() {
          _isLoading = true;
          _currentUrl = urlStr;
          _urlController.text = urlStr == 'about:blank' ? '' : urlStr;
          _isSecure = urlStr.startsWith('https://');
        });
      },
      onLoadStop: (controller, url) async {
        final urlStr = url?.toString() ?? '';
        final title = await controller.getTitle() ?? 'Untitled';
        final canGoBack = await controller.canGoBack();
        final canGoForward = await controller.canGoForward();

        setState(() {
          _isLoading = false;
          _loadingProgress = 0;
          _currentUrl = urlStr;
          _pageTitle = title;
          _canGoBack = canGoBack;
          _canGoForward = canGoForward;
          _isSecure = urlStr.startsWith('https://');
          if (urlStr != 'about:blank') {
            _urlController.text = urlStr;
          }
        });

        if (urlStr.isNotEmpty && urlStr != 'about:blank') {
          await _saveHistory(urlStr);
        }
      },
      onReceivedError: (controller, request, error) {
        setState(() => _isLoading = false);
      },
      onProgressChanged: (controller, progress) {
        setState(() => _loadingProgress = progress / 100.0);
      },
      onTitleChanged: (controller, title) {
        setState(() => _pageTitle = title ?? 'Untitled');
      },
      shouldOverrideUrlLoading: (controller, action) async {
        return NavigationActionPolicy.ALLOW;
      },
      // Inject JS to handle getUserMedia on HTTP
      onLoadResource: null,
      onScrollChanged: (controller, x, y) {
        setState(() {
          _showUrlBar = y <= _lastScrollY || y < 50;
          _lastScrollY = y.toDouble();
        });
      },
    );
  }

  Widget _buildBottomBar() {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: const Color(0xFF16213E),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _bottomBtn(
            icon: Icons.arrow_back_ios_rounded,
            onTap: _canGoBack
                ? () => _webViewController?.goBack()
                : null,
            enabled: _canGoBack,
          ),
          _bottomBtn(
            icon: Icons.arrow_forward_ios_rounded,
            onTap: _canGoForward
                ? () => _webViewController?.goForward()
                : null,
            enabled: _canGoForward,
          ),
          _bottomBtn(
            icon: Icons.home_rounded,
            onTap: () {
              _urlController.clear();
              _webViewController?.loadUrl(
                urlRequest: URLRequest(url: WebUri('about:blank')),
              );
            },
          ),
          _bottomBtn(
            icon: Icons.bookmark_border_rounded,
            onTap: () async {
              final result = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BookmarksScreen(bookmarks: _bookmarks),
                ),
              );
              if (result != null) _navigateTo(result);
            },
          ),
          _bottomBtn(
            icon: Icons.more_vert_rounded,
            onTap: _toggleMenu,
          ),
        ],
      ),
    );
  }

  Widget _bottomBtn({
    required IconData icon,
    VoidCallback? onTap,
    bool enabled = true,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        child: Icon(
          icon,
          size: 22,
          color: enabled
              ? Colors.white70
              : Colors.white.withOpacity(0.2),
        ),
      ),
    );
  }

  Widget _buildMenuOverlay() {
    return Positioned(
      bottom: 60,
      right: 8,
      child: FadeTransition(
        opacity: _menuAnim,
        child: ScaleTransition(
          scale: _menuAnim,
          alignment: Alignment.bottomRight,
          child: GestureDetector(
            onTap: () {},
            child: Container(
              width: 220,
              decoration: BoxDecoration(
                color: const Color(0xFF1E2A4A),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.4),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _menuItem(
                    icon: Icons.bookmark_add_rounded,
                    label: 'Add Bookmark',
                    onTap: () {
                      _toggleMenu();
                      _addBookmark();
                    },
                  ),
                  _menuDivider(),
                  _menuItem(
                    icon: Icons.history_rounded,
                    label: 'History',
                    onTap: () {
                      _toggleMenu();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => HistoryScreen(history: _history),
                        ),
                      ).then((url) {
                        if (url != null) _navigateTo(url);
                      });
                    },
                  ),
                  _menuDivider(),
                  _menuItem(
                    icon: Icons.copy_rounded,
                    label: 'Copy URL',
                    onTap: () {
                      _toggleMenu();
                      Clipboard.setData(ClipboardData(text: _currentUrl));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('URL copied'),
                          backgroundColor: const Color(0xFF16213E),
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                      );
                    },
                  ),
                  _menuDivider(),
                  _menuItem(
                    icon: Icons.delete_sweep_rounded,
                    label: 'Clear History',
                    onTap: () async {
                      _toggleMenu();
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.remove('history');
                      setState(() => _history = []);
                    },
                  ),
                  _menuDivider(),
                  _menuItem(
                    icon: Icons.info_outline_rounded,
                    label: 'Page Info',
                    onTap: () {
                      _toggleMenu();
                      showDialog(
                        context: context,
                        builder: (_) => AlertDialog(
                          backgroundColor: const Color(0xFF1E2A4A),
                          title: Text(_pageTitle,
                              style: const TextStyle(color: Colors.white)),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('URL: $_currentUrl',
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 12)),
                              const SizedBox(height: 8),
                              Text(
                                _isSecure
                                    ? '🔒 Secure (HTTPS)'
                                    : '⚠️ Not Secure (HTTP)',
                                style: TextStyle(
                                  color: _isSecure
                                      ? const Color(0xFF4CAF50)
                                      : const Color(0xFFFF9800),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Close',
                                  style:
                                      TextStyle(color: Color(0xFF4F8EF7))),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _menuItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 18, color: const Color(0xFF4F8EF7)),
            const SizedBox(width: 12),
            Text(label,
                style:
                    const TextStyle(color: Colors.white, fontSize: 14)),
          ],
        ),
      ),
    );
  }

  Widget _menuDivider() {
    return Divider(
      height: 1,
      color: Colors.white.withOpacity(0.08),
      indent: 16,
      endIndent: 16,
    );
  }
}
