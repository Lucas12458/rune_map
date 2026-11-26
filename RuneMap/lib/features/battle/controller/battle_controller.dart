import 'dart:math' as math;
import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame_3d/camera.dart';
import 'package:flame_3d/components.dart';
import 'package:flame_3d/game.dart';
import 'package:flame_3d/model.dart';
import 'package:flame_3d/parser.dart';
import 'package:flutter/material.dart';
import 'package:runemap/models/enemy.dart';

class SpiritBattleGame extends FlameGame3D with TapCallbacks {
  final EnemyType enemyType;
  final VoidCallback onEnemyKilled;

  SpiritBattleGame({
    required this.enemyType,
    required this.onEnemyKilled,
  });

  bool _isDefeated = false;
  late ModelComponent spiritEntity;
  double _elapsedTime = 0.0;
  final ValueNotifier<int> enemyHp = ValueNotifier<int>(100);

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    // 1. Positionnement de la caméra
    camera.projection = CameraProjection.perspective;
    camera.position = Vector3(0, 0.5, 2.8);
    camera.target = Vector3(0, 0, 0);

    // 2. Éclairage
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

    // 3. Chargement du modèle GLB selon le type d'ennemi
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

    // Activer l'overlay HUD
    overlays.add('hud');
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsedTime += dt;

    // Animation légère de lévitation centrée et rotation
    spiritEntity.position.y = -0.90 + math.sin(_elapsedTime * 3.0) * 0.12;
    spiritEntity.rotation.setAxisAngle(Vector3(0, 1, 0), _elapsedTime * 0.8);
  }

  @override
  void onTapDown(TapDownEvent event) {
    if (_isDefeated) return;
    if (enemyHp.value > 0) {
      enemyHp.value -= 10;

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