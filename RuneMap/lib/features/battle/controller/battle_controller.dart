import 'dart:math' as math;
import 'package:flame/events.dart';
import 'package:flame_3d/camera.dart';
import 'package:flame_3d/components.dart';
import 'package:flame_3d/game.dart';
import 'package:flame_3d/model.dart';
import 'package:flame_3d/parser.dart';
import 'package:flutter/material.dart';
import 'package:runemap/models/enemy.dart';

/// Moteur de jeu 3D pour la phase de combat contre les esprits (basé sur flame_3d).
/// Gère le rendu 3D du monstre, son éclairage, sa caméra, ses animations et les interactions tactiles (taps).
class SpiritBattleGame extends FlameGame3D with TapCallbacks {

  /// Type de l'ennemi affronté (détermine le modèle 3D et le shader)
  final EnemyType enemyType;

  /// Callback appelé lorsque l'ennemi est vaincu
  final VoidCallback onEnemyKilled;

  SpiritBattleGame({
    required this.enemyType,
    required this.onEnemyKilled,
  });

  bool _isDefeated = false;

  /// Entité 3D représentant le modèle du monstre
  late ModelComponent spiritEntity;

  double _elapsedTime = 0.0;

  /// Notificateur pour les points de vie (PV) de l'ennemi en temps réel
  final ValueNotifier<int> enemyHp = ValueNotifier<int>(100);

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    // 1. Positionnement et configuration de la caméra 3D perspective
    camera.projection = CameraProjection.perspective;
    camera.position = Vector3(0, 0.5, 2.8);
    camera.target = Vector3(0, 0, 0);

    // 2. Configuration de l'éclairage de la scène
    world.add(
      LightComponent.ambient(
        color: const Color(0xFFFFFFFF),
        intensity: 1.5,
      ),
    );
    world.add(
      LightComponent.point(
        position: Vector3(0, 2, 2),
        color: const Color(0xFFFFFFFF),
        intensity: 2.0,
      ),
    );

    // 3. Chargement du modèle GLB correspondant au type d'ennemi
    final modelName = switch (enemyType) {
      EnemyType.earth => 'Spirit_earth.glb',
      EnemyType.ether => 'Spirit_ether.glb',
      EnemyType.fire => 'Spirit_fire.glb',
      EnemyType.water => 'Spirit_water.glb',
    };

    final model = await ModelParser.parse('models/$modelName');
    spiritEntity = ModelComponent(
      model: model,
      position: Vector3(0, 0, -1),
      scale: Vector3.all(0.5),
    );

    await world.add(spiritEntity);

    // Activer l'overlay HUD pour l'interface de combat
    overlays.add('hud');
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsedTime += dt;

    // Animation continue : lévitation verticale et rotation lente sur l'axe Y
    spiritEntity.position.y = -0.90 + math.sin(_elapsedTime * 3.0) * 0.12;
    spiritEntity.rotation.setAxisAngle(Vector3(0, 1, 0), _elapsedTime * 0.8);
  }

  @override
  void onTapDown(TapDownEvent event) {
    if (_isDefeated) return;
    if (enemyHp.value > 0) {
      // Inflige 10 dégâts à l'ennemi lors d'un appui tactile
      enemyHp.value -= 10;

      // Effet visuel d'impact (rétrécissement temporaire)
      spiritEntity.scale = Vector3.all(0.4);
      Future.delayed(const Duration(milliseconds: 80), () {
        if (isLoaded && !_isDefeated) {
          spiritEntity.scale = Vector3.all(0.5);
        }
      });
      if (enemyHp.value <= 0) {
        _handleDefeat();
      }
    }
  }

  /// Gère la défaite de l'ennemi (animation finale et fermeture du combat)
  void _handleDefeat() {
    _isDefeated = true;
    spiritEntity.scale = Vector3.all(0.1);

    Future.delayed(const Duration(milliseconds: 600), () {
      if (isLoaded) {
        onEnemyKilled();
      }
    });
  }
}
