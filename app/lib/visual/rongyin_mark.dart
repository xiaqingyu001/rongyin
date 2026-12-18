import 'package:material_ui/material_ui.dart';

/// The existing RongYin brand mark, shared by the splash screen and easter egg.
class RongYinMark extends StatelessWidget {
  const RongYinMark({this.size = 54, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.29),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF243D68), Color(0xFF55416F)],
        ),
        border: Border.all(color: const Color(0xFF9BBCFF).withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF789BDF).withValues(alpha: 0.24),
            blurRadius: size * 0.34,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.pets_rounded, size: size * 0.57, color: Colors.white),
          Positioned(
            right: size * 0.10,
            bottom: size * 0.08,
            child: Icon(
              Icons.music_note_rounded,
              size: size * 0.31,
              color: const Color(0xFFC8D9FF),
            ),
          ),
        ],
      ),
    );
  }
}
