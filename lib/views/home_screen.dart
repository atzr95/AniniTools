import 'dart:async';

import 'package:flutter/material.dart';

import '../models/prefs.dart';
import '../services/light_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/kit/kit.dart';
import 'flashlight/light_page.dart';
import 'sensors/sensors_page.dart';

/// A sheet or a dialog is no PageRoute, so it does not cover the home screen.
final pageRoutes = RouteObserver<PageRoute<dynamic>>();

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with RouteAware, SingleTickerProviderStateMixin {
  // Anything but Sensors opens Light, also an old saved Compass tab.
  late int _page = Prefs().lastSelectedTab == 1 ? 1 : 0;
  late final _pages = PageController(initialPage: _page);
  late final AnimationController _fade;
  late final StreamSubscription<LightMessage> _messages;
  bool _covered = false;

  // The pages keep their state when the layout changes.
  final _lightKey = GlobalKey(), _sensorsKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _fade = AnimationController(
      vsync: this,
      duration: AppMotion.fade,
      value: 1,
    );
    final light = LightController();
    light.load();
    _messages = light.messages.listen((message) {
      if (!mounted) return;
      showAppMessage(
        context,
        message.text,
        kind: message.error ? MessageKind.error : MessageKind.note,
        icon: Icons.flashlight_off,
        aboveButtons: _covered,
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) pageRoutes.subscribe(this, route);
  }

  @override
  void dispose() {
    pageRoutes.unsubscribe(this);
    _messages.cancel();
    _pages.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  void didPushNext() => setState(() => _covered = true);

  @override
  void didPopNext() => setState(() => _covered = false);

  void _onPage(int page) {
    setState(() => _page = page);
    Prefs().lastSelectedTab = page;
  }

  void _goTo(int page) {
    if (page == _page) return;
    if (AppMotion.less(context)) {
      _pages.jumpToPage(page);
      _fade.forward(from: 0);
    } else {
      _pages.animateToPage(
        page,
        duration: AppMotion.time,
        curve: AppMotion.curve,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final layout = AppLayout.of(context);
    final wide = layout.wide;
    final light = LightPage(
      key: _lightKey,
      active: !_covered && (wide || _page == 0),
    );
    final sensors = SensorsPage(
      key: _sensorsKey,
      active: !_covered && (wide || _page == 1),
    );
    return Scaffold(
      // The keyboard only belongs to a sheet on top.
      resizeToAvoidBottomInset: false,
      bottomNavigationBar: wide
          ? null
          : _PageSwitch(pages: _pages, page: _page, onTap: _goTo),
      body: MediaQuery(
        // Scaffold takes the home bar out of it, but AppLayout needs it.
        data: MediaQuery.of(context),
        child: Padding(
          padding: EdgeInsets.only(top: layout.top),
          child: wide
              ? Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppSize.pageMax,
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: layout.edge),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: light),
                          const SizedBox(width: AppSpace.major),
                          Expanded(child: sensors),
                        ],
                      ),
                    ),
                  ),
                )
              : FadeTransition(
                  opacity: _fade,
                  child: PageView(
                    // Finds its page again after a wide layout.
                    key: const PageStorageKey('pages'),
                    controller: _pages,
                    onPageChanged: _onPage,
                    // Keeps the page beside alive, with its scroll place.
                    allowImplicitScrolling: true,
                    children: [
                      for (final page in [light, sensors])
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: layout.edge,
                          ),
                          child: page,
                        ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _PageSwitch extends StatelessWidget {
  const _PageSwitch({
    required this.pages,
    required this.page,
    required this.onTap,
  });

  final PageController pages;
  final int page;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final layout = AppLayout.of(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          layout.edge,
          0,
          layout.edge,
          layout.bottom,
        ),
        child: Stack(
          children: [
            Row(
              children: [
                Expanded(
                  child: ListenableBuilder(
                    listenable: LightController(),
                    builder: (context, _) => LightController().isOn
                        ? _button(0, 'Light on', AppColors.light)
                        : _button(0, 'Light'),
                  ),
                ),
                Expanded(child: _button(1, 'Sensors')),
              ],
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: pages,
                  builder: (context, _) {
                    final at = pages.hasClients && pages.position.haveDimensions
                        ? pages.page!
                        : page.toDouble();
                    return Align(
                      alignment: Alignment.topLeft,
                      child: FractionallySizedBox(
                        widthFactor: .5,
                        child: FractionalTranslation(
                          translation: Offset(at, 0),
                          child: const Center(
                            heightFactor: 1,
                            child: SizedBox(
                              width: AppSpace.major,
                              height: 2,
                              child: ColoredBox(color: AppColors.text),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _button(int index, String label, [Color? color]) => Semantics(
    button: true,
    selected: index == page,
    child: Pressable(
      onTap: () => onTap(index),
      pressed: Colors.transparent,
      radius: AppSpace.tile,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSize.button),
        child: Center(
          heightFactor: 1,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: (index == page ? AppText.bodyStrong : AppText.bodyMuted)
                .copyWith(color: color),
          ),
        ),
      ),
    ),
  );
}
