import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:async_task/async_task_extension.dart';
import 'package:bluebubbles/app/layouts/conversation_list/pages/conversation_list.dart';
import 'package:bluebubbles/app/layouts/settings/dialogs/custom_headers_dialog.dart';
import 'package:bluebubbles/app/layouts/settings/widgets/layout/settings_section.dart';
import 'package:bluebubbles/app/layouts/setup/dialogs/failed_to_scan_dialog.dart';
import 'package:bluebubbles/app/layouts/setup/pages/page_template.dart';
import 'package:bluebubbles/app/layouts/setup/pages/sync/qr_code_scanner.dart';
import 'package:bluebubbles/app/layouts/setup/setup_view.dart';
import 'package:bluebubbles/app/wrappers/stateful_boilerplate.dart';
import 'package:bluebubbles/src/rust/api/api.dart' as api;
import 'package:bluebubbles/helpers/helpers.dart';
import 'package:bluebubbles/services/rustpush/rustpush_service.dart';
import 'package:bluebubbles/services/services.dart';
import 'package:bluebubbles/utils/crypto_utils.dart';
import 'package:bluebubbles/utils/logger/logger.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge.dart';
import 'package:get/get.dart' hide Response;
import 'package:bluebubbles/amb/amb_links.dart';
import 'package:bluebubbles/amb/activation_diagnostics.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:convert/convert.dart';
import 'package:app_links/app_links.dart';

class HwInp extends StatefulWidget {
  @override
  State<HwInp> createState() => HwInpState();

  const HwInp({super.key});
}

class HwInpState extends OptimizedState<HwInp> {
  final TextEditingController codeController = TextEditingController();
  final controller = Get.find<SetupViewController>();
  final FocusNode focusNode = FocusNode();

  bool loading = false;
  // aMessages Bubbles has no paid hosted option; self-hosted is the only mode.
  final bool hosted = false;

  bool stagingMine = true;
  api.JoinedOsConfig? staging;
  api.DeviceInfo? stagingInfo;
  String deviceName = "";


  bool stagingNonInp = false;
  bool alreadyActivated = false;
  bool usingBeeper = false;


  Future<void> scanQRCode() async { 
    // Make sure we have the correct permissions
    PermissionStatus status = await Permission.camera.status;
    if (!status.isPermanentlyDenied && !status.isGranted) {
      final result = await Permission.camera.request();
      if (!result.isGranted) {
        showSnackbar("Error", "Camera permission required for QR scanning!");
        return;
      }
    } else if (status.isPermanentlyDenied) {
      showSnackbar("Error", "Camera permission permanently denied, please modify permissions from Android settings.");
      return;
    }

    // Open the QR Scanner and get the result
    try {
      final Uint8List? response = await Navigator.of(context).push(
        CupertinoPageRoute(
          builder: (BuildContext context) {
            return QRCodeScanner();
          },
      ),
      );
      if (response == null) {
        return;
      }
      String? text;
      try {
        text = utf8.decode(response).trim();
      } catch (_) {}
      if (response.length >= 4 && String.fromCharCodes(response.sublist(0, 4)) == "OABS") {
        showUnsupportedHardwareCode();
        return;
      } else if (text != null && text.isNotEmpty) {
        lastCheckedCode = "";
        codeController.text = text;
        await checkCode(text);
      } else { throw Exception("Bad data!"); }

    } catch (e) {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return FailedToScanDialog(title: "Error", exception: e.toString());
        },
      );
    }
  }

  void select(api.JoinedOsConfig parsed, bool mine) async {
    var info = await api.getDeviceInfo(config: parsed);
    setState(() {
      if (staging == null) {
        FocusManager.instance.primaryFocus?.unfocus();
      }
      staging = parsed;
      stagingMine = mine;
      stagingInfo = info;
      deviceName = RustPushBBUtils.modelToUser(stagingInfo!.name);
    });
  }

  String lastCheckedCode = "";
  String relayHost = "";
  String relayToken = "";

  void loadRelaySettings() {
    relayHost = ss.prefs.getString(ambRelayHostPrefKey) ?? "";
    relayToken = ss.prefs.getString("$ambRelayHostPrefKey.token") ?? "";
  }

  Future<void> saveRelaySettings(String host, String token) async {
    relayHost = host;
    relayToken = token.trim();
    await ss.prefs.setString(ambRelayHostPrefKey, relayHost);
    await ss.prefs.setString("$ambRelayHostPrefKey.token", relayToken);
  }

  void showUnsupportedHardwareCode() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: context.theme.colorScheme.properSurface,
        title: Text("Code not supported", style: context.theme.textTheme.titleLarge),
        content: Text(
          "This is an OpenBubbles hardware-info code. Using it requires OpenBubbles' closed-source \"OpenAbsinthe\" component, "
          "which is not part of aMessages Bubbles.\n\nRun a registration provider on your Mac or iPhone and connect it to your "
          "self-hosted relay instead, then enter the relay code here.",
          style: context.theme.textTheme.bodyLarge,
        ),
        actions: [
          TextButton(
            onPressed: () => launchUrl(Uri.parse(ambDocsActivation), mode: LaunchMode.externalApplication),
            child: Text("Activation guide", style: context.theme.textTheme.bodyLarge!.copyWith(color: context.theme.colorScheme.primary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text("Close", style: context.theme.textTheme.bodyLarge!.copyWith(color: context.theme.colorScheme.primary)),
          ),
        ],
      ),
    );
  }

  /// Activates through a registration relay the user runs themselves.
  ///
  /// Every IDS (re-)registration asks the provider (a Mac or iPhone the user
  /// controls) for fresh validation data through the relay. Nothing is
  /// generated or forged locally.
  Future<void> handleRelay(String code, {String? hostOverride}) async {
    final host = normalizeRelayHost(hostOverride ?? relayHost);
    if (host == null) {
      showSnackbar("Relay server needed", "Set your self-hosted relay URL first (Change Relay URL).");
      return;
    }
    if (code == lastCheckedCode && hostOverride == null) return;
    lastCheckedCode = code;
    try {
      if (staging == null) {
        FocusManager.instance.primaryFocus?.unfocus();
      }
      showSnackbar("Contacting provider", "Asking your device for validation data...");
      final token = relayToken.isEmpty ? null : relayToken;
      final parsed = await api.configFromRelay(code: code.trim().toUpperCase(), host: host, token: token);
      final ok = await api.validateRelay(configRef: parsed);
      if (ok == null) {
        showSnackbar("Validation failed", "The relay answered but the provider could not produce validation data. Is it online?");
        return;
      }
      if (hostOverride != null) await saveRelaySettings(host, relayToken);
      usingBeeper = true;
      showSnackbar("Provider connected", "Done");
      stagingNonInp = true;
      select(parsed, true);
    } catch (e) {
      lastCheckedCode = "";
      final diag = classifyActivationError(e);
      Logger.warn("activation (${diag.stage.name}): ${diag.redactedDetail}");
      showSnackbar(diag.title, diag.message);
      rethrow;
    }
  }

  Future<void> checkCode(String text) async {
    text = text.trim();
    if (text.isEmpty) return;
    // amessages-relay://connect?host=<relay url>&code=XXXX-XXXX-XXXX-XXXX
    if (text.startsWith("amessages-relay:")) {
      final uri = Uri.tryParse(text);
      final code = uri?.queryParameters["code"];
      final host = uri?.queryParameters["host"];
      if (uri == null || code == null || !looksLikeRelayCode(code)) {
        showSnackbar("Invalid code", "That aMessages relay link is malformed.");
        return;
      }
      await handleRelay(code, hostOverride: host);
      return;
    }
    if (looksLikeRelayCode(text)) {
      await handleRelay(text);
      return;
    }
    if (text.startsWith("$rpApiRoot/") || RegExp(r"^MB[A-Z0-9]{4}(-[A-Z0-9]{4}){3}$").hasMatch(text)) {
      showUnsupportedHardwareCode();
      return;
    }
    try {
      var data = base64Decode(text);
      if (String.fromCharCodes(data.take(4)) == "OABS" || (data.length == 517 && data[0] == 0x02)) {
        showUnsupportedHardwareCode();
        return;
      }
      setState(() => staging = stagingInfo = null);
    } catch (_) {
      setState(() => staging = stagingInfo = null);
    }
  }

  void updateInitial() async {
    Logger.debug("updating app link");
    final _appLinks = AppLinks();
    var link = await _appLinks.getLatestLink();

    if (link != null && link.toString().startsWith("amessages-relay:")) {
      checkCode(link.toString());
    } else {
      if (controller.config != null) {
        // restore
        stagingNonInp = true;
        alreadyActivated = true;
        select(controller.config!, ss.settings.macIsMine.value);
      }
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    loadRelaySettings();

    updateInitial();

    // Start listening to changes.
    codeController.addListener(() async {
      checkCode(codeController.text);
    });
  }

  Widget materialButton(Widget inner, bool selected, void Function() onTap) {
    if (!selected) {
      return Container(
        decoration: BoxDecoration(
          border: Border.all(color: context.theme.colorScheme.primary),
          borderRadius: BorderRadius.circular(15),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: inner,
          )
        ),
      );
    }
    return Material(
      borderRadius: BorderRadius.circular(15),
      color: context.theme.colorScheme.primary,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.all(17),
          child: inner
        )
      ),
    );
  }


  @override
  Widget build(BuildContext context) {
    return SetupPageTemplate(
      title: staging == null ? "Activation" : stagingMine ? "My Device" : "Shared Device",
      customSubtitle: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Align(
          alignment: Alignment.centerLeft,
          child: RichText(
            text: TextSpan(
              style: context.theme.textTheme.bodyLarge!.apply(
                fontSizeDelta: 1.5,
                color: context.theme.colorScheme.outline,
              ).copyWith(height: 2),
              children: staging != null ? [
                const TextSpan(
                  text: "This device has no access to your Apple account or messages."
                ),
              ] : [
                const TextSpan(
                  text: "To activate iMessage, Apple requires validation from a real Apple device. Run a registration provider on your own Mac or iPhone (or one you have permission to use) and connect it to your self-hosted relay."
                ),
              ]
            ),
          ),
        ),
      ),
      subtitle: "",
      customButton: Column(
        children: [
          ErrorText(parentController: controller),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: Theme(
                    data: context.theme.copyWith(
                      inputDecorationTheme: InputDecorationTheme(
                        labelStyle: TextStyle(color: context.theme.colorScheme.outline),
                      ),
                    ),
                    child: Column(
                      children: [
                        if(stagingInfo != null)
                          SettingsSection(
                            backgroundColor: tileColor,
                            children: [
                              Center(
                                child: Column(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(25),
                                      child: Icon(
                                        RustPushBBUtils.getIcon(deviceName),
                                        size: 200,
                                        color: context.theme.colorScheme.properOnSurface,
                                      ),
                                    ),
                                    Text(deviceName, style: context.theme.textTheme.titleLarge),
                                    const SizedBox(height: 10),
                                    Text(stagingInfo?.serial ?? ""),
                                    const SizedBox(height: 10),
                                    Text(stagingInfo?.osVersion ?? ""),
                                    const SizedBox(height: 25),
                                  ],
                                )
                              ),
                            ],
                          ),
                        if (usingBeeper)
                        Container(
                          child: Text(
                            "Keep the provider device online and connected to your relay. It is asked for fresh validation data every time this phone re-registers with Apple.",
                            style: context.theme.textTheme.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                        ),
                        if (!stagingNonInp)
                        const SizedBox(height: 20),
                        if(!stagingNonInp && stagingInfo == null)
                        Row(
                          children: [
                            Expanded(
                              child: materialButton(
                                Column(
                                  mainAxisSize: MainAxisSize.max,
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text("Self-hosted",
                                        style: context.theme.textTheme.titleMedium!.copyWith(color: hosted ? null : context.theme.colorScheme.onPrimary)),
                                    Text("Free. Uses your own Mac or iPhone running a registration provider, through a relay you host. Phone-number registration needs an iPhone provider.",
                                        style: context.theme.textTheme.bodySmall!.copyWith(color: hosted ? null : context.theme.colorScheme.onPrimary)),
                                  ],
                                ),
                                !hosted,
                                () {}
                              )
                            )
                          ],
                          mainAxisSize: MainAxisSize.max,
                        ),
                        if (!stagingNonInp && stagingInfo == null)
                        const SizedBox(height: 10),
                        if (!stagingNonInp && !hosted)
                        Container(
                          child: Focus(
                            focusNode: focusNode,
                            onKey: (node, event) {
                              if (event is RawKeyDownEvent &&
                                  !event.data.isShiftPressed &&
                                  event.logicalKey == LogicalKeyboardKey.tab) {
                                node.nextFocus();
                                return KeyEventResult.handled;
                              }
                              return KeyEventResult.ignored;
                            },
                            child: TextField(
                              cursorColor: context.theme.colorScheme.primary,
                              autocorrect: false,
                              autofocus: false,
                              controller: codeController,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (value) {
                                lastCheckedCode = "";
                                checkCode(codeController.text);
                              },
                              decoration: InputDecoration(
                                enabledBorder: OutlineInputBorder(
                                    borderSide: BorderSide(color: context.theme.colorScheme.outline),
                                    borderRadius: BorderRadius.circular(20)),
                                focusedBorder: OutlineInputBorder(
                                    borderSide: BorderSide(color: context.theme.colorScheme.primary),
                                    borderRadius: BorderRadius.circular(20)),
                                labelText: "Enter Code",
                              ),
                            ),
                          ),
                        ),
                        if (!stagingNonInp && !hosted && stagingInfo == null)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(3, 12, 3, 5),
                          child: Row(
                            children: [
                              GestureDetector(
                                onTap: () {
                                  launchUrl(Uri.parse(ambDocsActivation), mode: LaunchMode.externalApplication);
                                },
                                child: Text(
                                  'Learn how to get a code',
                                  style: context.theme.textTheme.bodySmall!.apply(color: Colors.blue),
                                ),
                              ),
                              Text(
                                '  •  ',
                                style: context.theme.textTheme.bodySmall,
                              ),
                              GestureDetector(
                                onTap: () {
                                  final server = TextEditingController(text: relayHost);
                                  final token = TextEditingController(text: relayToken);
                                  showDialog(
                                    context: Get.context!,
                                    builder: (_) {
                                      return AlertDialog(
                                        actions: [
                                          TextButton(
                                            child: Text("Cancel", style: Get.context!.theme.textTheme.bodyLarge!.copyWith(color: Get.context!.theme.colorScheme.primary)),
                                            onPressed: () => Get.back(),
                                          ),
                                          TextButton(
                                            child: Text("OK", style: Get.context!.theme.textTheme.bodyLarge!.copyWith(color: Get.context!.theme.colorScheme.primary)),
                                            onPressed: () async {
                                              final normalized = normalizeRelayHost(server.text);
                                              if (normalized == null) {
                                                showSnackbar("Invalid URL", "Use https://, or http:// only for LAN/Tailscale addresses.");
                                                return;
                                              }
                                              await saveRelaySettings(normalized, token.text);
                                              lastCheckedCode = "";
                                              Get.back();
                                              checkCode(codeController.text);
                                            },
                                          ),
                                        ],
                                        content: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            TextField(
                                              controller: server,
                                              autofocus: true,
                                              keyboardType: TextInputType.url,
                                              textInputAction: TextInputAction.next,
                                              decoration: const InputDecoration(
                                                labelText: "Relay server URL",
                                                hintText: "https://relay.example.com",
                                                border: OutlineInputBorder(),
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                            TextField(
                                              controller: token,
                                              obscureText: true,
                                              textInputAction: TextInputAction.done,
                                              decoration: const InputDecoration(
                                                labelText: "Access token (optional)",
                                                border: OutlineInputBorder(),
                                              ),
                                            ),
                                          ],
                                        ),
                                        title: Text("Self-hosted relay", style: Get.context!.theme.textTheme.titleLarge),
                                        backgroundColor: Get.context!.theme.colorScheme.properSurface,
                                      );
                                    }
                                );
                                },
                                child: Text(
                                  'Change Relay URL',
                                  style: context.theme.textTheme.bodySmall!.apply(color: Colors.blue),
                                ),
                              ),
                            ],
                          )
                        ),
                        if (!stagingNonInp && stagingInfo == null)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
                          child: Text("Your messages go straight to Apple servers. The relay and provider only ever see validation requests, never your Apple Account password or messages.",
                                            style: context.theme.textTheme.bodySmall!),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(25),
                                gradient: LinearGradient(
                                  begin: AlignmentDirectional.topStart,
                                  colors: [HexColor('2772C3'), HexColor('5CA7F8').darkenPercent(5)],
                                ),
                              ),
                              height: 40,
                              padding: const EdgeInsets.all(2),
                              child: ElevatedButton(
                                style: ButtonStyle(
                                  shape: MaterialStateProperty.all<RoundedRectangleBorder>(
                                    RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20.0),
                                    ),
                                  ),
                                  backgroundColor: MaterialStateProperty.all(context.theme.colorScheme.background),
                                  shadowColor: MaterialStateProperty.all(context.theme.colorScheme.background),
                                  maximumSize: MaterialStateProperty.all(const Size(200, 36)),
                                  minimumSize: MaterialStateProperty.all(const Size(30, 30)),
                                ),
                                onPressed: loading ? null : () async {
                                  if (stagingNonInp) {
                                    setState(() {
                                      stagingNonInp = false;
                                      staging = stagingInfo = null;
                                      codeController.clear();
                                      alreadyActivated = false;
                                      usingBeeper = false;
                                    });
                                  } else {
                                    goBack();
                                  }
                                },
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(stagingNonInp ? Icons.close : Icons.arrow_back, color: context.theme.colorScheme.onBackground, size: 20),
                                    const SizedBox(width: 10),
                                    Text(stagingNonInp ? "Cancel" : "Back",
                                        style: context.theme.textTheme.bodyLarge!
                                            .apply(fontSizeFactor: 1.1, color: context.theme.colorScheme.onBackground)),
                                  ],
                                ),
                              ),
                            ),
                            if (staging == null && !kIsDesktop && !loading && !hosted)
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(25),
                                gradient: LinearGradient(
                                  begin: AlignmentDirectional.topStart,
                                  colors: [HexColor('2772C3'), HexColor('5CA7F8').darkenPercent(5)],
                                ),
                              ),
                              height: 40,
                              padding: const EdgeInsets.all(2),
                              child: ElevatedButton(
                                style: ButtonStyle(
                                  shape: MaterialStateProperty.all<RoundedRectangleBorder>(
                                    RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20.0),
                                    ),
                                  ),
                                  backgroundColor: MaterialStateProperty.all(context.theme.colorScheme.background),
                                  shadowColor: MaterialStateProperty.all(context.theme.colorScheme.background),
                                  maximumSize: MaterialStateProperty.all(const Size(200, 36)),
                                  minimumSize: MaterialStateProperty.all(const Size(30, 30)),
                                ),
                                onPressed: loading ? null : () async {
                                  scanQRCode();
                                },
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text("Scan Code",
                                        style: context.theme.textTheme.bodyLarge!
                                            .apply(fontSizeFactor: 1.1, color: context.theme.colorScheme.onBackground)),
                                    const SizedBox(width: 10),
                                    Icon(Icons.qr_code, color: context.theme.colorScheme.onBackground, size: 20),
                                  ],
                                ),
                              ),
                            ),
                            if (staging != null || kIsDesktop || loading)
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(25),
                                gradient: LinearGradient(
                                  begin: AlignmentDirectional.topStart,
                                  colors: loading || (kIsDesktop && staging == null) ? [HexColor('777777'), HexColor('777777')] : [HexColor('2772C3'), HexColor('5CA7F8').darkenPercent(5)],
                                ),
                              ),
                              height: 40,
                              child: ElevatedButton(
                                style: ButtonStyle(
                                  shape: MaterialStateProperty.all<RoundedRectangleBorder>(
                                    RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20.0),
                                    ),
                                  ),
                                  backgroundColor: MaterialStateProperty.all(Colors.transparent),
                                  shadowColor: MaterialStateProperty.all(Colors.transparent),
                                  maximumSize: MaterialStateProperty.all(const Size(200, 36)),
                                  minimumSize: MaterialStateProperty.all(const Size(30, 30)),
                                ),
                                onPressed: loading || (kIsDesktop && staging == null) ? null : () async {
                                  ss.settings.customHeaders.value = {};
                                  http.onInit();
                                  connect(staging!);
                                },
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Opacity(opacity: loading ? 0 : 1, child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(kIsDesktop && staging == null ? "Continue" : "Use this Device",
                                            style: context.theme.textTheme.bodyLarge!
                                                .apply(fontSizeFactor: 1.1, color: Colors.white)),
                                        const SizedBox(width: 10),
                                        const Icon(Icons.arrow_forward, color: Colors.white, size: 20),
                                      ],
                                    )),
                                    if (loading)
                                    buildProgressIndicator(context, brightness: Brightness.dark),
                                  ],
                                )
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  void goBack() {
    controller.twoFaCreds = null;
    FocusManager.instance.primaryFocus?.unfocus();
    controller.pageController.previousPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  Future<void> connect(api.JoinedOsConfig config) async {
    setState(() {
      loading = true;
    });
    controller.updateConnectError("");
    try {
      if (!alreadyActivated) {
        ss.settings.macIsMine.value = stagingMine;
        ss.settings.deviceIsHosted.value = false;
        ss.settings.hostedToken.value = null;
        ss.settings.save();

        controller.identity = api.newNgmIdentity();
        controller.config = config;
        controller.cachedState = null;
        controller.destroyConnection();

        api.resetAnisette(path: pushService.statePath);
        controller.anisette?.dispose();
        controller.anisette = null;


        controller.currentPhoneUsers = {}; // reset validated phone numbers as we have a new token now
        var list = ss.settings.cachedCodes.entries.toList();
        for (var items in list) {
          if (!items.key.startsWith("sms-auth-")) continue;
          ss.settings.cachedCodes.remove(items.key);
        }
        ss.saveSettings();
      }
      
      if (controller.connection == null) {
        var data = await api.setupPush(config: controller.config!, identity: controller.identity!, statePath: pushService.statePath, state: controller.cachedState);
        controller.connection = data.$1;
        controller.anisette = await api.makeAnisette(path: pushService.statePath, config: controller.config!, conn: controller.connection!);
      }

      var state = await api.getDeviceInfo(config: controller.config!);
      controller.supportsPhoneReg.value = state.name.contains("iPhone") || state.name.contains("iPod") || state.name.contains("iPad");
      // controller.updatePhoneReg();
      Future.delayed(const Duration(milliseconds: 200), () {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  Icons.security,
                  size: 40,
                  color: Colors.blue,
                ),
                SizedBox(height: 12),
                Text("You're in control"),
              ],
            ),
            content: const Text('A new Apple device will appear on your Apple Account.\n\nAll keys and account credentials are generated and stored locally on this device. The new device does not have any access to your Apple Account or Messages.'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  controller.pageController.nextPage(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                  );
                },
                child: const Text('Next'),
              ),
            ],
          ),
        );
      });
    } catch (e) {
      if (e is AnyhowException) {
        controller.updateConnectError(e.message);
      }
      rethrow;
    } finally {
      setState(() {
        loading = false;
      });
    }
    // var response = await api.registerIds(state: pushService.state, validationData: validationData);
    // if (response != 0) {
    //   controller.updateConnectError("Error registering with IDS: $response");
    //   return;
    // }
    // await pushService.configured();
    // await setup.finishSetup();
    // Get.offAll(() => ConversationList(
    //     showArchivedChats: false,
    //     showUnknownSenders: false,
    //   ),
    //   routeName: "",
    //   duration: Duration.zero,
    //   transition: Transition.noTransition
    // );
    // Get.delete<SetupViewController>(force: true);
  }

}