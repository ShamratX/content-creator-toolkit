import 'package:flutter/material.dart';

import '../../widgets/ad_banner.dart';
import '../../widgets/app_icon.dart';
import '../menu/menu_tab.dart';
import '../tools/caption_generator_screen.dart';
import '../tools/image_prompt_generator_screen.dart';
import '../tools/prompt_to_video_screen.dart';
import '../tools/text_to_speech_screen.dart';

/// §8: bottom nav shell wrapping the 4 tool tabs + Menu.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _tabs = [
    CaptionGeneratorScreen(),
    PromptToVideoScreen(),
    ImagePromptGeneratorScreen(),
    TextToSpeechScreen(),
    MenuTab(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: IndexedStack(index: _index, children: _tabs),
          ),
          // §9: banner on the 4 tool tabs only, not the Menu tab.
          if (_index < 4) const AdBanner(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        items: const [
          BottomNavigationBarItem(icon: AppIcon('tab_captions', size: 22), label: 'Captions'),
          BottomNavigationBarItem(icon: AppIcon('tab_video', size: 22), label: 'Video'),
          BottomNavigationBarItem(icon: AppIcon('tab_image', size: 22), label: 'Image'),
          BottomNavigationBarItem(icon: AppIcon('tab_audio', size: 22), label: 'Audio'),
          BottomNavigationBarItem(icon: AppIcon('tab_menu', size: 22), label: 'Menu'),
        ],
      ),
    );
  }
}
