import 'dart:math' as math;
import 'dart:ui';
import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flame/widgets.dart';
import 'package:flutter/material.dart';
import '../../models/enemy.dart';
import 'controller/battle_controller.dart';

/// Écran de combat affichant l'arène 3D Flame et les effets visuels de shaders par élément.
class BattleScreen extends StatefulWidget {
  /// Type d'ennemi définissant l'apparence 3D et le shader de l'élément (feu, eau, terre, éther)
  final EnemyType enemyType;
  const BattleScreen({super.key, this.enemyType = EnemyType.ether});

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen> {
  late final SpiritBattleGame _game;
  late final Future<void> _initFuture;

  /// Cache statique pour stocker et éviter de recompiler les programmes de shaders à chaque combat
  static final Map<String, Future<FragmentProgram>> _programCache = {};

  static Future<FragmentProgram> _loadProgram(String assetPath) {
    return _programCache.putIfAbsent(
      assetPath,
          () => FragmentProgram.fromAsset(assetPath),
    );
  }

  @override
  void initState() {
    super.initState();

    // Initialisation du jeu 3D Flame
    _game = SpiritBattleGame(
      enemyType: widget.enemyType,
      onEnemyKilled: () {
        if (mounted) {
          Navigator.of(context).pop(true);
        }
      },
    );

    // Sélection du shader fragmentaire en fonction du type d'ennemi
    final shaderPath = switch (widget.enemyType) {
      EnemyType.water => 'assets/shaders/water.frag',
      EnemyType.ether => 'assets/shaders/fog.frag',
      EnemyType.earth => 'assets/shaders/earth.frag',
      EnemyType.fire => 'assets/shaders/fire.frag',
    };

    final shaderFuture = _loadProgram(shaderPath);

    // Chargement simultané du shader et des assets graphiques des boutons
    _initFuture = Future.wait([
      shaderFuture,
      Flame.images.loadAll(['Button_Normal.png', 'Button_Active.png']),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    const double buttonWidth = 114.0;
    const double assetAspectRatio = 3;

    return FutureBuilder(
      future: _initFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: Colors.black,
            body: Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
          );
        }

        final data = snapshot.data as List?;
        final shaderProgram = data?[0] as FragmentProgram?;

        return Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              // 1. Rendu du jeu 3D (Flame) avec superposition de l'interface HUD
              GameWidget<SpiritBattleGame>(
                game: _game,
                overlayBuilderMap: {
                  'hud': (context, activeGame) {
                    return SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24.0,
                                vertical: 16.0,
                              ),
                              child: ValueListenableBuilder<int>(
                                valueListenable: activeGame.enemyHp,
                                builder: (context, hp, child) {
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Text(
                                            'PV',
                                            style: TextStyle(
                                              color: Colors.white70,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Text(
                                            '$hp / 100',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: LinearProgressIndicator(
                                          value: (hp / 100).clamp(0.0, 1.0),
                                          minHeight: 12,
                                          backgroundColor: Colors.white24,
                                          valueColor:
                                          const AlwaysStoppedAnimation<Color>(
                                            Colors.redAccent,
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SpriteButton.asset(
                                  path: 'Button_Normal.png',
                                  pressedPath: 'Button_Active.png',
                                  onPressed: () => Navigator.of(context).pop(),
                                  width: buttonWidth,
                                  height: buttonWidth / assetAspectRatio,
                                  label: const Text(
                                    'Fuir',
                                    style: TextStyle(color: Color(0xffffffff)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                },
              ),

              // 2. Superposition du Shader graphique animé (non bloquant pour les interactions tactiles)
              if (shaderProgram != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ShaderOverlayWidget(
                      program: shaderProgram,
                      enemyType: widget.enemyType,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Widget gérant l'animation temporelle continue du shader
class ShaderOverlayWidget extends StatefulWidget {
  final FragmentProgram program;
  final EnemyType enemyType;

  const ShaderOverlayWidget({
    super.key,
    required this.program,
    required this.enemyType,
  });

  @override
  State<ShaderOverlayWidget> createState() => _ShaderOverlayWidgetState();
}

class _ShaderOverlayWidgetState extends State<ShaderOverlayWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final FragmentShader _shader;

  @override
  void initState() {
    super.initState();
    _shader = widget.program.fragmentShader();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          painter: ElementShaderPainter(
            shader: _shader,
            enemyType: widget.enemyType,
            time: _controller.value * 20.0,
          ),
          size: Size.infinite,
        );
      },
    );
  }
}

/// Painter personnalisé appliquant les uniformes GLSL du shader selon le type d'élément
class ElementShaderPainter extends CustomPainter {
  final FragmentShader shader;
  final EnemyType enemyType;
  final double time;

  ElementShaderPainter({
    required this.shader,
    required this.enemyType,
    required this.time,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Transmission des dimensions de l'écran au shader
    shader.setFloat(0, size.width);
    shader.setFloat(1, size.height);

    // Configuration des paramètres spécifiques en fonction de l'élément magique
    switch (enemyType) {
      case EnemyType.ether:
        final groundPos = 0.5 + 0.3 * math.sin(time * 0.3);
        shader.setFloat(2, groundPos);
        shader.setFloat(3, 0.1);
        shader.setFloat(4, 0.4);
        shader.setFloat(5, time);
      case EnemyType.water:
      case EnemyType.fire:
      case EnemyType.earth:
        shader.setFloat(2, time);
    }

    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant ElementShaderPainter oldDelegate) {
    return oldDelegate.time != time || oldDelegate.enemyType != enemyType;
  }
}
