import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game_audio.dart';
import 'pass_messages.dart';
import 'round_editor.dart';

const int boardRows = 10;
const int boardColumns = 16;
const int toolSlots = 10;
const Duration _playerStepDuration = Duration(milliseconds: 560);
const Duration _bombFuseDuration = Duration(seconds: 3);
const Duration _laserBreakDelay = Duration(milliseconds: 1500);
const Duration _fanBreakDelay = Duration(milliseconds: 1500);
const Duration _laserBombPrimeDuration = Duration(seconds: 1);
const Duration _chainBombFuseDuration = Duration(milliseconds: 420);
const Duration _fanPushDuration = Duration(seconds: 2);
const Duration _fanAnimationDuration = Duration(milliseconds: 410);
const List<String> _fanNorthAnimationFrames = <String>[
  'assets/images/fan_anim/north/frame_00.png',
  'assets/images/fan_anim/north/frame_01.png',
  'assets/images/fan_anim/north/frame_02.png',
  'assets/images/fan_anim/north/frame_03.png',
  'assets/images/fan_anim/north/frame_04.png',
  'assets/images/fan_anim/north/frame_05.png',
  'assets/images/fan_anim/north/frame_06.png',
  'assets/images/fan_anim/north/frame_07.png',
];
const List<String> _fanSouthAnimationFrames = <String>[
  'assets/images/fan_anim/south/frame_00.png',
  'assets/images/fan_anim/south/frame_01.png',
  'assets/images/fan_anim/south/frame_02.png',
  'assets/images/fan_anim/south/frame_03.png',
  'assets/images/fan_anim/south/frame_04.png',
  'assets/images/fan_anim/south/frame_05.png',
  'assets/images/fan_anim/south/frame_06.png',
  'assets/images/fan_anim/south/frame_07.png',
];
const List<String> _fanEastAnimationFrames = <String>[
  'assets/images/fan_anim/east/frame_00.png',
  'assets/images/fan_anim/east/frame_01.png',
  'assets/images/fan_anim/east/frame_02.png',
  'assets/images/fan_anim/east/frame_03.png',
  'assets/images/fan_anim/east/frame_04.png',
  'assets/images/fan_anim/east/frame_05.png',
  'assets/images/fan_anim/east/frame_06.png',
  'assets/images/fan_anim/east/frame_07.png',
];
const List<String> _fanWestAnimationFrames = <String>[
  'assets/images/fan_anim/west/frame_00.png',
  'assets/images/fan_anim/west/frame_01.png',
  'assets/images/fan_anim/west/frame_02.png',
  'assets/images/fan_anim/west/frame_03.png',
  'assets/images/fan_anim/west/frame_04.png',
  'assets/images/fan_anim/west/frame_05.png',
  'assets/images/fan_anim/west/frame_06.png',
  'assets/images/fan_anim/west/frame_07.png',
];
const List<String> _targetAnimationFrames = <String>[
  'assets/images/target_anim/frame_00.png',
  'assets/images/target_anim/frame_01.png',
  'assets/images/target_anim/frame_02.png',
  'assets/images/target_anim/frame_03.png',
  'assets/images/target_anim/frame_04.png',
  'assets/images/target_anim/frame_05.png',
  'assets/images/target_anim/frame_06.png',
  'assets/images/target_anim/frame_07.png',
];
const int _initialRoundFromArgs = int.fromEnvironment(
  'INITIAL_ROUND',
  defaultValue: 1,
);

void main() {
  runApp(MyApp(initialRound: _sanitizedInitialRound(_initialRoundFromArgs)));
}

int _sanitizedInitialRound(int value) => value < 1 ? 1 : value;

enum BoardComponent {
  wall,
  laser,
  fan,
  mirrorSlash,
  mirrorBackslash,
  bomb,
  torch,
  bucket,
  hammer,
  wrenchClockwise,
  wrenchCounterClockwise,
}

enum BeamDirection { up, right, down, left }

enum AppLanguage { zh, en }

enum BoardTileType { normal, heatPlate, freezePlate }

enum SpriteState { normal, wet, frozen, floating }

enum HammerSmashEffect { laser, fan, mirror }

@immutable
class BoardCoordinate {
  const BoardCoordinate(this.x, this.y);

  final int x;
  final int y;

  @override
  bool operator ==(Object other) {
    return other is BoardCoordinate && other.x == x && other.y == y;
  }

  @override
  int get hashCode => Object.hash(x, y);

  factory BoardCoordinate.fromJson(Map<String, dynamic> json) {
    return BoardCoordinate(json['x'] as int, json['y'] as int);
  }
}

class RoundConfig {
  RoundConfig({
    required this.walls,
    required this.tileTypes,
    required this.boardComponents,
    required this.boardBeamDirections,
    required this.pickupComponents,
    required this.pickupBeamDirections,
    required this.toolSlots,
    required this.toolSlotBeamDirections,
    required this.spriteStart,
    required this.target,
    required this.titleZh,
    required this.titleEn,
    required this.hintZh,
    required this.hintEn,
  });

  final Set<BoardCoordinate> walls;
  final Map<BoardCoordinate, BoardTileType> tileTypes;
  final Map<BoardCoordinate, BoardComponent> boardComponents;
  final Map<BoardCoordinate, BeamDirection> boardBeamDirections;
  final Map<BoardCoordinate, BoardComponent> pickupComponents;
  final Map<BoardCoordinate, BeamDirection> pickupBeamDirections;
  final List<BoardComponent?> toolSlots;
  final Map<int, BeamDirection> toolSlotBeamDirections;
  final BoardCoordinate spriteStart;
  final BoardCoordinate target;
  final String titleZh;
  final String titleEn;
  final String hintZh;
  final String hintEn;

  factory RoundConfig.fromJson(Map<String, dynamic> json) {
    final walls = ((json['walls'] as List<dynamic>? ?? <dynamic>[]))
        .map((item) => BoardCoordinate.fromJson(item as Map<String, dynamic>))
        .toSet();
    final tileTypes = <BoardCoordinate, BoardTileType>{};
    for (final item in (json['tiles'] as List<dynamic>? ?? <dynamic>[])) {
      final tileJson = item as Map<String, dynamic>;
      final coordinate = BoardCoordinate.fromJson(
        tileJson['position'] as Map<String, dynamic>,
      );
      final tileType = _boardTileTypeFromJson(tileJson);
      if (tileType != null) {
        tileTypes[coordinate] = tileType;
      }
    }

    final boardComponents = <BoardCoordinate, BoardComponent>{
      for (final wall in walls) wall: BoardComponent.wall,
    };
    final boardBeamDirections = <BoardCoordinate, BeamDirection>{};
    for (final item in (json['boardTools'] as List<dynamic>? ?? <dynamic>[])) {
      final toolJson = item as Map<String, dynamic>;
      final coordinate = BoardCoordinate.fromJson(
        toolJson['position'] as Map<String, dynamic>,
      );
      final component = _boardComponentFromJson(toolJson);
      boardComponents[coordinate] = component;
      if (component == BoardComponent.laser ||
          component == BoardComponent.fan) {
        boardBeamDirections[coordinate] = _beamDirectionFromString(
          toolJson['direction'] as String,
        );
      }
    }

    final pickupComponents = <BoardCoordinate, BoardComponent>{};
    final pickupBeamDirections = <BoardCoordinate, BeamDirection>{};
    for (final item in (json['pickupTools'] as List<dynamic>? ?? <dynamic>[])) {
      final toolJson = item as Map<String, dynamic>;
      final coordinate = BoardCoordinate.fromJson(
        toolJson['position'] as Map<String, dynamic>,
      );
      final component = _boardComponentFromJson(toolJson);
      pickupComponents[coordinate] = component;
      if (component == BoardComponent.laser ||
          component == BoardComponent.fan) {
        pickupBeamDirections[coordinate] = _beamDirectionFromString(
          toolJson['direction'] as String,
        );
      }
    }

    final toolSlots = List<BoardComponent?>.filled(toolSlotsCount, null);
    final toolSlotBeamDirections = <int, BeamDirection>{};
    for (final item in (json['toolPanel'] as List<dynamic>? ?? <dynamic>[])) {
      final toolJson = item as Map<String, dynamic>;
      final slot = toolJson['slot'] as int;
      final component = _boardComponentFromJson(toolJson);
      toolSlots[slot] = component;
      if (component == BoardComponent.laser ||
          component == BoardComponent.fan) {
        toolSlotBeamDirections[slot] = _beamDirectionFromString(
          toolJson['direction'] as String,
        );
      }
    }

    return RoundConfig(
      walls: walls,
      tileTypes: tileTypes,
      boardComponents: boardComponents,
      boardBeamDirections: boardBeamDirections,
      pickupComponents: pickupComponents,
      pickupBeamDirections: pickupBeamDirections,
      toolSlots: toolSlots,
      toolSlotBeamDirections: toolSlotBeamDirections,
      spriteStart: BoardCoordinate.fromJson(
        json['spriteStart'] as Map<String, dynamic>,
      ),
      target: BoardCoordinate.fromJson(json['target'] as Map<String, dynamic>),
      titleZh: _localizedField(json, 'title', 'zh'),
      titleEn: _localizedField(json, 'title', 'en'),
      hintZh: _localizedField(json, 'hint', 'zh'),
      hintEn: _localizedField(json, 'hint', 'en'),
    );
  }

  String titleFor(AppLanguage language) =>
      language == AppLanguage.zh ? titleZh : titleEn;

  String hintFor(AppLanguage language) =>
      language == AppLanguage.zh ? hintZh : hintEn;
}

const int toolSlotsCount = toolSlots;

String _localizedField(
  Map<String, dynamic> json,
  String key,
  String languageCode,
) {
  final value = json[key];
  if (value is Map<String, dynamic>) {
    return value[languageCode] as String? ?? '';
  }
  return '';
}

BoardComponent _boardComponentFromJson(Map<String, dynamic> json) {
  final type = json['type'] as String;
  return switch (type) {
    'wall' => BoardComponent.wall,
    'laser' => BoardComponent.laser,
    'fan' => BoardComponent.fan,
    'bomb' => BoardComponent.bomb,
    'torch' => BoardComponent.torch,
    'bucket' => BoardComponent.bucket,
    'hammer' => BoardComponent.hammer,
    'wrench' => switch (json['direction'] as String) {
      'clockwise' => BoardComponent.wrenchClockwise,
      'counterclockwise' => BoardComponent.wrenchCounterClockwise,
      _ => throw FormatException('Unknown wrench direction'),
    },
    'mirror' => switch (json['direction'] as String) {
      '/' => BoardComponent.mirrorSlash,
      '\\' => BoardComponent.mirrorBackslash,
      _ => throw FormatException('Unknown mirror direction'),
    },
    _ => throw FormatException('Unknown component type: $type'),
  };
}

BoardTileType? _boardTileTypeFromJson(Map<String, dynamic> json) {
  final type = json['type'] as String?;
  return switch (type) {
    'heat_plate' => BoardTileType.heatPlate,
    'freeze_plate' => BoardTileType.freezePlate,
    _ => null,
  };
}

BeamDirection _beamDirectionFromString(String value) {
  return switch (value) {
    'north' => BeamDirection.up,
    'east' => BeamDirection.right,
    'south' => BeamDirection.down,
    'west' => BeamDirection.left,
    _ => throw FormatException('Unknown laser direction: $value'),
  };
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.initialRound});

  final int initialRound;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cubing Pig',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: const ColorScheme.light(
          primary: Color(0xFF356859),
          secondary: Color(0xFFF2B544),
          surface: Color(0xFFF7F2E7),
        ),
        scaffoldBackgroundColor: const Color(0xFFE9E2D3),
        useMaterial3: true,
      ),
      home: CubingPigWorkbenchPage(initialRound: initialRound),
    );
  }
}

class CubingPigWorkbenchPage extends StatefulWidget {
  const CubingPigWorkbenchPage({super.key, required this.initialRound});

  final int initialRound;

  @override
  State<CubingPigWorkbenchPage> createState() => _CubingPigWorkbenchPageState();
}

class _CubingPigWorkbenchPageState extends State<CubingPigWorkbenchPage>
    with TickerProviderStateMixin {
  static const String _passMessagesAssetPath =
      'assets/config/pass_messages.json';

  RoundConfig? _roundConfig;
  int _selectedToolIndex = 0;
  final Map<BoardCoordinate, BoardComponent> _boardComponents = {};
  final Map<BoardCoordinate, BoardTileType> _tileTypes = {};
  final Map<BoardCoordinate, BeamDirection> _boardBeamDirections = {};
  final Map<BoardCoordinate, BoardComponent> _pickupComponents = {};
  final Map<BoardCoordinate, BeamDirection> _pickupBeamDirections = {};
  final List<BoardComponent?> _toolSlotsState = List<BoardComponent?>.filled(
    toolSlotsCount,
    null,
  );
  final Map<int, BeamDirection> _toolSlotBeamDirectionsState = {};
  final Map<BoardCoordinate, BoardComponent> _placedComponents = {};
  final Map<BoardCoordinate, BeamDirection> _placedBeamDirections = {};
  final Map<BoardCoordinate, Timer> _bombTimers = {};
  final Map<BoardCoordinate, Timer> _laserHeatTimers = {};
  final Map<BoardCoordinate, Timer> _fanHeatTimers = {};
  final Map<BoardCoordinate, Timer> _laserBombPrimeTimers = {};
  final Set<BoardCoordinate> _armedBombs = {};
  final Set<BoardCoordinate> _heatedLasers = {};
  final Set<BoardCoordinate> _heatedFans = {};
  final Set<BoardCoordinate> _primedLasers = {};
  final Set<BoardCoordinate> _explosionTiles = {};
  final Map<BoardCoordinate, HammerSmashEffect> _hammerSmashEffects = {};
  final Map<BoardCoordinate, Timer> _hammerSmashEffectTimers = {};
  BoardCoordinate? _hoveredCoordinate;
  BoardCoordinate _playerCoordinate = const BoardCoordinate(0, 0);
  SpriteState _spriteState = SpriteState.normal;
  late final AnimationController _jumpController;
  late final AnimationController _deathController;
  late final AnimationController _fanPushController;
  Timer? _gameOverOverlayTimer;
  Timer? _explosionEffectTimer;
  final GameAudioController _audioController = GameAudioController();
  int _playerMovementRequestId = 0;
  bool _isFanPushAnimating = false;
  Offset? _playerVisualBoardPosition;
  Animation<Offset>? _fanPushAnimation;
  bool _isGameOver = false;
  bool _isPlayerDead = false;
  bool _showGameOverOverlay = false;
  bool _isRoundPassed = false;
  bool _isShowingPassedDialog = false;
  bool _isShowingGameCompleteDialog = false;
  bool _isShowingRoundIntro = false;
  bool _isMuted = true;
  int _roundNumber = 1;
  AppLanguage _language = AppLanguage.en;
  final Random _random = Random();
  PassMessageCatalog _passMessageCatalog = const PassMessageCatalog([]);

  @override
  void initState() {
    super.initState();
    _roundNumber = widget.initialRound;
    _loadPassMessages();
    unawaited(_audioController.startMusic());
    _jumpController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..repeat(reverse: true);
    _deathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fanPushController =
        AnimationController(vsync: this, duration: _fanPushDuration)
          ..addListener(() {
            final animation = _fanPushAnimation;
            if (animation == null || !mounted) {
              return;
            }
            setState(() {
              _playerVisualBoardPosition = animation.value;
            });
          });
    _loadRound(_roundNumber);
  }

  Future<void> _loadPassMessages() async {
    try {
      final catalog = await PassMessageCatalog.loadFromAsset(
        _passMessagesAssetPath,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _passMessageCatalog = catalog;
      });
    } on FlutterError {
      // Keep the game usable even if the asset is missing.
    } on FormatException {
      // Keep the game usable even if the config is malformed.
    }
  }

  @override
  void dispose() {
    _gameOverOverlayTimer?.cancel();
    _explosionEffectTimer?.cancel();
    for (final timer in _bombTimers.values) {
      timer.cancel();
    }
    for (final timer in _laserHeatTimers.values) {
      timer.cancel();
    }
    for (final timer in _fanHeatTimers.values) {
      timer.cancel();
    }
    for (final timer in _laserBombPrimeTimers.values) {
      timer.cancel();
    }
    for (final timer in _hammerSmashEffectTimers.values) {
      timer.cancel();
    }
    _jumpController.dispose();
    _deathController.dispose();
    _fanPushController.dispose();
    unawaited(_audioController.dispose());
    super.dispose();
  }

  void _selectTool(int index) {
    if (_isGameOver || _isRoundPassed) {
      return;
    }

    setState(() {
      _selectedToolIndex = index;
    });
  }

  KeyEventResult _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    final slotIndex = _slotIndexForKeyboardKey(event.logicalKey);
    if (slotIndex == null) {
      return KeyEventResult.ignored;
    }

    _selectTool(slotIndex);
    return KeyEventResult.handled;
  }

  int? _slotIndexForKeyboardKey(LogicalKeyboardKey key) {
    return switch (key) {
      LogicalKeyboardKey.digit1 || LogicalKeyboardKey.numpad1 => 0,
      LogicalKeyboardKey.digit2 || LogicalKeyboardKey.numpad2 => 1,
      LogicalKeyboardKey.digit3 || LogicalKeyboardKey.numpad3 => 2,
      LogicalKeyboardKey.digit4 || LogicalKeyboardKey.numpad4 => 3,
      LogicalKeyboardKey.digit5 || LogicalKeyboardKey.numpad5 => 4,
      LogicalKeyboardKey.digit6 || LogicalKeyboardKey.numpad6 => 5,
      LogicalKeyboardKey.digit7 || LogicalKeyboardKey.numpad7 => 6,
      LogicalKeyboardKey.digit8 || LogicalKeyboardKey.numpad8 => 7,
      LogicalKeyboardKey.digit9 || LogicalKeyboardKey.numpad9 => 8,
      LogicalKeyboardKey.digit0 || LogicalKeyboardKey.numpad0 => 9,
      _ => null,
    };
  }

  void _replay() {
    _resetRoundState();
    _showRoundIntroDialog();
  }

  Future<void> _nextRound() async {
    final nextRound = _roundNumber + 1;
    final loaded = await _loadRound(nextRound, allowFallback: false);
    if (loaded) return;
    _showGameCompleteDialog();
  }

  void _resetRoundState() {
    if (_roundConfig == null) {
      return;
    }
    setState(() {
      _selectedToolIndex = 0;
      _boardComponents
        ..clear()
        ..addAll(_roundConfig!.boardComponents);
      _tileTypes
        ..clear()
        ..addAll(_roundConfig!.tileTypes);
      _boardBeamDirections
        ..clear()
        ..addAll(_roundConfig!.boardBeamDirections);
      _pickupComponents
        ..clear()
        ..addAll(_roundConfig!.pickupComponents);
      _pickupBeamDirections
        ..clear()
        ..addAll(_roundConfig!.pickupBeamDirections);
      _toolSlotsState.setAll(0, _roundConfig!.toolSlots);
      _toolSlotBeamDirectionsState
        ..clear()
        ..addAll(_roundConfig!.toolSlotBeamDirections);
      _placedComponents.clear();
      _placedBeamDirections.clear();
      for (final timer in _bombTimers.values) {
        timer.cancel();
      }
      _bombTimers.clear();
      for (final timer in _laserHeatTimers.values) {
        timer.cancel();
      }
      _laserHeatTimers.clear();
      for (final timer in _fanHeatTimers.values) {
        timer.cancel();
      }
      _fanHeatTimers.clear();
      for (final timer in _laserBombPrimeTimers.values) {
        timer.cancel();
      }
      _laserBombPrimeTimers.clear();
      _armedBombs.clear();
      _heatedLasers.clear();
      _heatedFans.clear();
      _primedLasers.clear();
      _explosionTiles.clear();
      for (final timer in _hammerSmashEffectTimers.values) {
        timer.cancel();
      }
      _hammerSmashEffectTimers.clear();
      _hammerSmashEffects.clear();
      _hoveredCoordinate = null;
      _playerMovementRequestId++;
      _isFanPushAnimating = false;
      _playerVisualBoardPosition = null;
      _fanPushController.stop();
      _playerCoordinate = _roundConfig!.spriteStart;
      _spriteState = _spriteStateForCoordinate(_playerCoordinate);
      _isGameOver = false;
      _isPlayerDead = false;
      _showGameOverOverlay = false;
      _isRoundPassed = false;
      _isShowingPassedDialog = false;
      _isShowingGameCompleteDialog = false;
    });
    _gameOverOverlayTimer?.cancel();
    _explosionEffectTimer?.cancel();
    _deathController.reset();
    _afterBoardStateChanged();
  }

  Future<void> _handleBoardTap(BoardCoordinate coordinate) async {
    if (_roundConfig == null) {
      return;
    }

    if (_isGameOver || _isRoundPassed || _isFanPushAnimating) {
      return;
    }

    if (_selectedToolIndex == 0) {
      await _movePlayerTo(coordinate);
      return;
    }

    final selectedTool = _toolSlotsState[_selectedToolIndex];
    if (selectedTool == BoardComponent.wrenchClockwise ||
        selectedTool == BoardComponent.wrenchCounterClockwise) {
      _applyWrenchToCoordinate(
        coordinate,
        clockwise: selectedTool == BoardComponent.wrenchClockwise,
      );
      return;
    }
    if (selectedTool == BoardComponent.torch) {
      _applyTorchToCoordinate(coordinate);
      return;
    }
    if (selectedTool == BoardComponent.bucket) {
      _applyBucketToCoordinate(coordinate);
      return;
    }
    if (selectedTool == BoardComponent.hammer) {
      _applyHammerToCoordinate(coordinate);
      return;
    }

    _placeSelectedTool(coordinate);
  }

  void _placeSelectedTool(BoardCoordinate coordinate) {
    if (_isGameOver || _isRoundPassed) {
      return;
    }

    final component = _toolSlotsState[_selectedToolIndex];
    final roundConfig = _roundConfig;
    if (component == null) {
      return;
    }

    if (roundConfig == null ||
        _boardComponents.containsKey(coordinate) ||
        _pickupComponents.containsKey(coordinate) ||
        _placedComponents.containsKey(coordinate) ||
        (_tileTypes[coordinate] ?? BoardTileType.normal) !=
            BoardTileType.normal ||
        coordinate == _playerCoordinate) {
      return;
    }

    setState(() {
      _placedComponents[coordinate] = component;
      final beamDirection = _toolBeamDirectionForIndex(_selectedToolIndex);
      if (beamDirection != null) {
        _placedBeamDirections[coordinate] = beamDirection;
      }
      _consumeSelectedTool();
      _selectedToolIndex = 0;
      _hoveredCoordinate = null;
    });
    _afterBoardStateChanged();
  }

  Future<void> _movePlayerTo(BoardCoordinate target) async {
    final roundConfig = _roundConfig;
    if (target == _playerCoordinate ||
        _spriteState == SpriteState.frozen ||
        _spriteState == SpriteState.floating) {
      return;
    }
    if (roundConfig == null) {
      return;
    }

    final blockedTiles = <BoardCoordinate>{
      ..._boardComponents.keys,
      ..._placedComponents.keys,
    };

    if (blockedTiles.contains(target)) {
      return;
    }

    final path = _findPath(
      start: _playerCoordinate,
      target: target,
      blockedTiles: blockedTiles,
    );

    if (path == null || path.isEmpty) {
      return;
    }

    final movementRequestId = ++_playerMovementRequestId;
    for (final step in path) {
      if (!mounted || movementRequestId != _playerMovementRequestId) {
        return;
      }

      setState(() {
        _playerCoordinate = step;
        _collectPickupAt(_playerCoordinate);
        _syncSpriteStateWithCurrentTile();
      });

      if (_spriteState == SpriteState.floating) {
        _afterBoardStateChanged();
      } else if (_currentBeamTiles().containsKey(_playerCoordinate)) {
        _handleLaserHitOnPlayer();
      } else if (_playerCoordinate == roundConfig.target) {
        _isRoundPassed = true;
        _showPassedDialog();
      }

      if (_spriteState == SpriteState.frozen ||
          _spriteState == SpriteState.floating) {
        return;
      }

      if (_isGameOver || _isRoundPassed) {
        return;
      }
      await Future<void>.delayed(_playerStepDuration);
      if (movementRequestId != _playerMovementRequestId) {
        return;
      }
    }
  }

  List<BoardCoordinate>? _findPath({
    required BoardCoordinate start,
    required BoardCoordinate target,
    required Set<BoardCoordinate> blockedTiles,
  }) {
    final openSet = <BoardCoordinate>[start];
    final previous = <BoardCoordinate, BoardCoordinate?>{start: null};
    final gScore = <BoardCoordinate, int>{start: 0};
    final closedSet = <BoardCoordinate>{};

    while (openSet.isNotEmpty) {
      openSet.sort(
        (a, b) =>
            _fScore(a, target, gScore).compareTo(_fScore(b, target, gScore)),
      );
      final current = openSet.removeAt(0);
      if (current == target) {
        break;
      }
      closedSet.add(current);

      final neighbors = _neighborsOf(current).toList()
        ..sort(
          (a, b) => _neighborPreference(
            current,
            target,
            a,
          ).compareTo(_neighborPreference(current, target, b)),
        );

      for (final next in neighbors) {
        if (blockedTiles.contains(next) || closedSet.contains(next)) {
          continue;
        }

        final tentativeG = gScore[current]! + _stepCost(current, next);
        final existingG = gScore[next];
        if (existingG != null && tentativeG >= existingG) {
          continue;
        }

        previous[next] = current;
        gScore[next] = tentativeG;
        if (!openSet.contains(next)) {
          openSet.add(next);
        }
      }
    }

    if (!previous.containsKey(target)) {
      return null;
    }

    final path = <BoardCoordinate>[];
    BoardCoordinate? current = target;
    while (current != null && current != start) {
      path.add(current);
      current = previous[current];
    }

    return path.reversed.toList();
  }

  Iterable<BoardCoordinate> _neighborsOf(BoardCoordinate coordinate) sync* {
    const directions = [
      BoardCoordinate(0, -1),
      BoardCoordinate(1, -1),
      BoardCoordinate(1, 0),
      BoardCoordinate(1, 1),
      BoardCoordinate(0, 1),
      BoardCoordinate(-1, 1),
      BoardCoordinate(-1, 0),
      BoardCoordinate(-1, -1),
    ];

    for (final direction in directions) {
      final next = BoardCoordinate(
        coordinate.x + direction.x,
        coordinate.y + direction.y,
      );
      if (_isInsideBoard(next)) {
        yield next;
      }
    }
  }

  bool _isInsideBoard(BoardCoordinate coordinate) {
    return coordinate.x >= 0 &&
        coordinate.x < boardColumns &&
        coordinate.y >= 0 &&
        coordinate.y < boardRows;
  }

  int _distanceToTarget(BoardCoordinate from, BoardCoordinate target) {
    final dx = (target.x - from.x).abs();
    final dy = (target.y - from.y).abs();
    final diagonalSteps = dx < dy ? dx : dy;
    final straightSteps = dx > dy ? dx - dy : dy - dx;
    return diagonalSteps * 14 + straightSteps * 10;
  }

  int _alignmentScore(
    BoardCoordinate current,
    BoardCoordinate target,
    BoardCoordinate candidate,
  ) {
    final desiredX = target.x - current.x;
    final desiredY = target.y - current.y;
    final moveX = candidate.x - current.x;
    final moveY = candidate.y - current.y;
    return desiredX * moveX + desiredY * moveY;
  }

  int _stepCost(BoardCoordinate from, BoardCoordinate to) {
    final dx = (to.x - from.x).abs();
    final dy = (to.y - from.y).abs();
    return dx == 1 && dy == 1 ? 14 : 10;
  }

  int _fScore(
    BoardCoordinate coordinate,
    BoardCoordinate target,
    Map<BoardCoordinate, int> gScore,
  ) {
    return gScore[coordinate]! + _distanceToTarget(coordinate, target);
  }

  int _neighborPreference(
    BoardCoordinate current,
    BoardCoordinate target,
    BoardCoordinate candidate,
  ) {
    final alignment = _alignmentScore(current, target, candidate);
    final stepCost = _stepCost(current, candidate);
    return -alignment * 100 + stepCost;
  }

  BeamDirection? _toolBeamDirectionForIndex(int index) {
    return _toolSlotBeamDirectionsState[index];
  }

  void _consumeSelectedTool() {
    for (var index = _selectedToolIndex; index < toolSlotsCount - 1; index++) {
      _toolSlotsState[index] = _toolSlotsState[index + 1];
      if (_toolSlotBeamDirectionsState.containsKey(index + 1)) {
        _toolSlotBeamDirectionsState[index] =
            _toolSlotBeamDirectionsState[index + 1]!;
      } else {
        _toolSlotBeamDirectionsState.remove(index);
      }
    }
    _toolSlotsState[toolSlotsCount - 1] = null;
    _toolSlotBeamDirectionsState.remove(toolSlotsCount - 1);
  }

  void _collectPickupAt(BoardCoordinate coordinate) {
    final component = _pickupComponents[coordinate];
    if (component == null) {
      return;
    }

    final emptySlot = _toolSlotsState.indexOf(null, 1);
    if (emptySlot == -1) {
      return;
    }

    _toolSlotsState[emptySlot] = component;
    final beamDirection = _pickupBeamDirections.remove(coordinate);
    if (beamDirection != null) {
      _toolSlotBeamDirectionsState[emptySlot] = beamDirection;
    }
    _pickupComponents.remove(coordinate);
    unawaited(_audioController.playPickup());
  }

  void _collectPickupIfPlayerCanTakeCurrentTile() {
    if (_spriteState == SpriteState.floating) {
      return;
    }
    _collectPickupAt(_playerCoordinate);
  }

  void _applyWrenchToCoordinate(
    BoardCoordinate coordinate, {
    required bool clockwise,
  }) {
    final roundConfig = _roundConfig;
    if (roundConfig == null) {
      return;
    }

    final placedComponent = _placedComponents[coordinate];
    if (_isRotatableToolComponent(placedComponent)) {
      setState(() {
        _placedComponents[coordinate] = _rotateToolComponent(
          placedComponent!,
          clockwise: clockwise,
        );
        if (placedComponent == BoardComponent.laser ||
            placedComponent == BoardComponent.fan) {
          _placedBeamDirections[coordinate] = _rotateToolBeamDirection(
            _placedBeamDirections[coordinate] ?? BeamDirection.down,
            clockwise: clockwise,
          );
        }
        _consumeSelectedTool();
        _selectedToolIndex = 0;
        _hoveredCoordinate = null;
      });
      _afterBoardStateChanged();
      return;
    }

    final boardComponent = _boardComponents[coordinate];
    if (!_isRotatableToolComponent(boardComponent)) {
      return;
    }

    setState(() {
      _boardComponents[coordinate] = _rotateToolComponent(
        boardComponent!,
        clockwise: clockwise,
      );
      if (boardComponent == BoardComponent.laser ||
          boardComponent == BoardComponent.fan) {
        _boardBeamDirections[coordinate] = _rotateToolBeamDirection(
          _boardBeamDirections[coordinate] ?? BeamDirection.down,
          clockwise: clockwise,
        );
      }
      _consumeSelectedTool();
      _selectedToolIndex = 0;
      _hoveredCoordinate = null;
    });
    _afterBoardStateChanged();
  }

  void _afterBoardStateChanged({bool allowFanPush = true}) {
    final beamTiles = _currentBeamTiles();
    _syncBombTriggers(beamTiles);
    _syncLaserHeat(beamTiles);
    _syncFanHeat(beamTiles);
    _syncSpriteStateWithCurrentTile();
    if (allowFanPush && _startFanPushIfNeeded()) {
      return;
    }
    if (beamTiles.containsKey(_playerCoordinate)) {
      if (_spriteState == SpriteState.floating) {
        // Floating sprite is immune to beam damage.
      } else if (_spriteState == SpriteState.wet) {
        setState(() {
          _spriteState = _spriteStateForCoordinate(
            _playerCoordinate,
            fallback: SpriteState.normal,
          );
        });
        return;
      } else {
        _triggerGameOver();
        return;
      }
    }
    if (_roundConfig != null && _playerCoordinate == _roundConfig!.target) {
      _isRoundPassed = true;
      _showPassedDialog();
    }
  }

  bool _startFanPushIfNeeded() {
    if (_spriteState != SpriteState.floating || _isFanPushAnimating) {
      return false;
    }

    final components = _currentComponents();
    final directions = _currentBeamDirections();
    final fanDelta = _combinedFanDeltaForCoordinate(
      components: components,
      directions: directions,
      target: _playerCoordinate,
    );
    if (fanDelta == const BoardCoordinate(0, 0)) {
      return false;
    }

    final fanPath = _fanPushPath(
      start: _playerCoordinate,
      delta: fanDelta,
      steps: 2,
    );
    if (fanPath.isEmpty) {
      return false;
    }

    _isFanPushAnimating = true;
    unawaited(_animateFanPush(fanPath));
    return true;
  }

  Future<void> _animateFanPush(List<BoardCoordinate> path) async {
    final movementRequestId = ++_playerMovementRequestId;
    final start = _playerCoordinate;
    final end = path.last;
    setState(() {
      _playerVisualBoardPosition = Offset(
        start.x.toDouble(),
        start.y.toDouble(),
      );
    });

    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted ||
        movementRequestId != _playerMovementRequestId ||
        _isGameOver ||
        _isRoundPassed) {
      _isFanPushAnimating = false;
      _playerVisualBoardPosition = null;
      return;
    }

    _fanPushAnimation =
        Tween<Offset>(
          begin: Offset(start.x.toDouble(), start.y.toDouble()),
          end: Offset(end.x.toDouble(), end.y.toDouble()),
        ).animate(
          CurvedAnimation(parent: _fanPushController, curve: Curves.linear),
        );

    await _fanPushController.forward(from: 0);
    if (!mounted ||
        movementRequestId != _playerMovementRequestId ||
        _isGameOver ||
        _isRoundPassed) {
      _isFanPushAnimating = false;
      _playerVisualBoardPosition = null;
      return;
    }

    setState(() {
      _playerCoordinate = end;
      _playerVisualBoardPosition = null;
      _collectPickupAt(_playerCoordinate);
      _syncSpriteStateWithCurrentTile();
    });
    _isFanPushAnimating = false;
    _afterBoardStateChanged();
  }

  BoardCoordinate _combinedFanDeltaForCoordinate({
    required Map<BoardCoordinate, BoardComponent> components,
    required Map<BoardCoordinate, BeamDirection> directions,
    required BoardCoordinate target,
  }) {
    final pushUp = _hasFanPushingTowards(
      components: components,
      directions: directions,
      target: target,
      direction: BeamDirection.up,
    );
    final pushRight = _hasFanPushingTowards(
      components: components,
      directions: directions,
      target: target,
      direction: BeamDirection.right,
    );
    final pushDown = _hasFanPushingTowards(
      components: components,
      directions: directions,
      target: target,
      direction: BeamDirection.down,
    );
    final pushLeft = _hasFanPushingTowards(
      components: components,
      directions: directions,
      target: target,
      direction: BeamDirection.left,
    );

    final dx = (pushRight ? 1 : 0) - (pushLeft ? 1 : 0);
    final dy = (pushDown ? 1 : 0) - (pushUp ? 1 : 0);
    return BoardCoordinate(dx, dy);
  }

  bool _hasFanPushingTowards({
    required Map<BoardCoordinate, BoardComponent> components,
    required Map<BoardCoordinate, BeamDirection> directions,
    required BoardCoordinate target,
    required BeamDirection direction,
  }) {
    final fanCoordinate = switch (direction) {
      BeamDirection.up => BoardCoordinate(target.x, target.y + 1),
      BeamDirection.right => BoardCoordinate(target.x - 1, target.y),
      BeamDirection.down => BoardCoordinate(target.x, target.y - 1),
      BeamDirection.left => BoardCoordinate(target.x + 1, target.y),
    };
    if (!_isInsideBoard(fanCoordinate)) {
      return false;
    }
    return components[fanCoordinate] == BoardComponent.fan &&
        (directions[fanCoordinate] ?? BeamDirection.down) == direction;
  }

  List<BoardCoordinate> _fanPushPath({
    required BoardCoordinate start,
    required BoardCoordinate delta,
    required int steps,
  }) {
    final path = <BoardCoordinate>[];
    var current = start;
    for (var index = 0; index < steps; index++) {
      final next = BoardCoordinate(current.x + delta.x, current.y + delta.y);
      if (!_isInsideBoard(next)) {
        break;
      }
      current = next;
      path.add(current);
    }
    return path;
  }

  Map<BoardCoordinate, BoardComponent> _currentComponents() {
    return {..._boardComponents, ..._placedComponents};
  }

  Map<BoardCoordinate, BeamDirection> _currentBeamDirections() {
    return {..._boardBeamDirections, ..._placedBeamDirections};
  }

  Map<BoardCoordinate, BeamTrace> _currentBeamTiles() {
    return _computeBeamTiles(_currentComponents(), _currentBeamDirections());
  }

  void _syncBombTriggers(Map<BoardCoordinate, BeamTrace> beamTiles) {
    final components = _currentComponents();
    final bombCoordinates = components.entries
        .where((entry) => entry.value == BoardComponent.bomb)
        .map((entry) => entry.key)
        .toSet();

    final staleTimers = _bombTimers.keys
        .where((coordinate) => !bombCoordinates.contains(coordinate))
        .toList();
    for (final coordinate in staleTimers) {
      _bombTimers.remove(coordinate)?.cancel();
      _armedBombs.remove(coordinate);
    }

    for (final coordinate in bombCoordinates) {
      if (!beamTiles.containsKey(coordinate)) {
        continue;
      }
      _armBomb(coordinate, delay: _bombFuseDuration);
    }
  }

  void _syncLaserHeat(Map<BoardCoordinate, BeamTrace> beamTiles) {
    final components = _currentComponents();
    final directions = _currentBeamDirections();
    final laserCoordinates = components.entries
        .where((entry) => entry.value == BoardComponent.laser)
        .map((entry) => entry.key)
        .toSet();

    final staleTimers = _laserHeatTimers.keys
        .where((coordinate) => !laserCoordinates.contains(coordinate))
        .toList();
    for (final coordinate in staleTimers) {
      _laserHeatTimers.remove(coordinate)?.cancel();
      _heatedLasers.remove(coordinate);
    }

    final newlyHeated = <BoardCoordinate>[];
    for (final coordinate in laserCoordinates) {
      if (!_isLaserHitByExternalBeam(
            target: coordinate,
            components: components,
            directions: directions,
          ) ||
          _laserHeatTimers.containsKey(coordinate)) {
        continue;
      }
      newlyHeated.add(coordinate);
      _laserHeatTimers[coordinate] = Timer(_laserBreakDelay, () {
        _laserHeatTimers.remove(coordinate);
        _heatedLasers.remove(coordinate);
        if (_currentComponentAt(coordinate) != BoardComponent.laser) {
          return;
        }
        setState(() {
          _removeComponentAt(coordinate);
        });
        _afterBoardStateChanged();
      });
    }

    if (newlyHeated.isNotEmpty && mounted) {
      setState(() {
        _heatedLasers.addAll(newlyHeated);
      });
    }
  }

  void _syncFanHeat(Map<BoardCoordinate, BeamTrace> beamTiles) {
    final components = _currentComponents();
    final fanCoordinates = components.entries
        .where((entry) => entry.value == BoardComponent.fan)
        .map((entry) => entry.key)
        .toSet();

    final staleTimers = _fanHeatTimers.keys
        .where((coordinate) => !fanCoordinates.contains(coordinate))
        .toList();
    for (final coordinate in staleTimers) {
      _fanHeatTimers.remove(coordinate)?.cancel();
      _heatedFans.remove(coordinate);
    }

    final newlyHeated = <BoardCoordinate>[];
    for (final coordinate in fanCoordinates) {
      if (!beamTiles.containsKey(coordinate) ||
          _fanHeatTimers.containsKey(coordinate)) {
        continue;
      }
      newlyHeated.add(coordinate);
      _fanHeatTimers[coordinate] = Timer(_fanBreakDelay, () {
        _fanHeatTimers.remove(coordinate);
        _heatedFans.remove(coordinate);
        if (_currentComponentAt(coordinate) != BoardComponent.fan) {
          return;
        }
        setState(() {
          _removeComponentAt(coordinate);
        });
        _afterBoardStateChanged();
      });
    }

    if (newlyHeated.isNotEmpty && mounted) {
      setState(() {
        _heatedFans.addAll(newlyHeated);
      });
    }
  }

  bool _isLaserHitByExternalBeam({
    required BoardCoordinate target,
    required Map<BoardCoordinate, BoardComponent> components,
    required Map<BoardCoordinate, BeamDirection> directions,
  }) {
    for (final entry in components.entries) {
      if (entry.key == target || entry.value != BoardComponent.laser) {
        continue;
      }
      final direction = directions[entry.key] ?? BeamDirection.down;
      if (_doesBeamFromLaserHitCoordinate(
        laser: entry.key,
        direction: direction,
        target: target,
        components: components,
      )) {
        return true;
      }
    }
    return false;
  }

  bool _doesBeamFromLaserHitCoordinate({
    required BoardCoordinate laser,
    required BeamDirection direction,
    required BoardCoordinate target,
    required Map<BoardCoordinate, BoardComponent> components,
  }) {
    final visitedStates = <(BoardCoordinate, BeamDirection)>{};
    var currentDirection = direction;
    var current = _stepCoordinate(laser, currentDirection);

    while (_isInsideBoardGlobal(current)) {
      final state = (current, currentDirection);
      if (!visitedStates.add(state)) {
        return false;
      }
      if (current == target) {
        return true;
      }

      final component = components[current];
      if (component == BoardComponent.wall ||
          component == BoardComponent.laser ||
          component == BoardComponent.fan) {
        return false;
      }

      if (component == BoardComponent.mirrorSlash) {
        currentDirection = _reflectOnSlashMirror(currentDirection);
      } else if (component == BoardComponent.mirrorBackslash) {
        currentDirection = _reflectOnBackslashMirror(currentDirection);
      }

      current = _stepCoordinate(current, currentDirection);
    }

    return false;
  }

  bool _armBomb(BoardCoordinate coordinate, {required Duration delay}) {
    if (_currentComponentAt(coordinate) != BoardComponent.bomb ||
        _bombTimers.containsKey(coordinate)) {
      return false;
    }

    _bombTimers[coordinate] = Timer(delay, () {
      _bombTimers.remove(coordinate);
      _armedBombs.remove(coordinate);
      _explodeBomb(coordinate);
    });

    if (mounted) {
      setState(() {
        _armedBombs.add(coordinate);
      });
    }
    return true;
  }

  void _explodeBomb(BoardCoordinate start) {
    final initialComponents = _currentComponents();
    if (initialComponents[start] != BoardComponent.bomb) {
      return;
    }
    unawaited(_audioController.playBombExplosion());

    final affectedTiles = <BoardCoordinate>{};
    final chainBombs = <BoardCoordinate>{};
    for (final neighbor in _adjacentCoordinates(start)) {
      affectedTiles.add(neighbor);
      if (initialComponents[neighbor] == BoardComponent.bomb) {
        chainBombs.add(neighbor);
      }
    }

    _bombTimers.remove(start)?.cancel();
    _armedBombs.remove(start);

    final explosionTiles = <BoardCoordinate>{start, ...affectedTiles};
    _showExplosionEffect(explosionTiles);

    setState(() {
      _removeComponentAt(start);
      for (final coordinate in affectedTiles) {
        if (_pickupComponents.containsKey(coordinate)) {
          continue;
        }
        final component = _currentComponentAt(coordinate);
        if (component == null ||
            component == BoardComponent.wall ||
            component == BoardComponent.bomb) {
          continue;
        }
        if (component == BoardComponent.laser) {
          _primeLaserForBombDestruction(coordinate);
          continue;
        }
        _removeComponentAt(coordinate);
      }
    });

    for (final coordinate in chainBombs) {
      _armBomb(coordinate, delay: _chainBombFuseDuration);
    }

    if ((start == _playerCoordinate ||
            affectedTiles.contains(_playerCoordinate)) &&
        _spriteState != SpriteState.floating) {
      _triggerGameOver();
      return;
    }

    _afterBoardStateChanged();
  }

  void _applyTorchToCoordinate(BoardCoordinate coordinate) {
    if (coordinate == _playerCoordinate && _spriteState == SpriteState.frozen) {
      setState(() {
        _spriteState = SpriteState.wet;
        _consumeSelectedTool();
        _selectedToolIndex = 0;
        _hoveredCoordinate = null;
      });
      return;
    }

    final component = _currentComponentAt(coordinate);
    if (component != BoardComponent.bomb) {
      return;
    }

    final armed = _armBomb(coordinate, delay: _bombFuseDuration);
    if (!armed) {
      return;
    }

    setState(() {
      _consumeSelectedTool();
      _selectedToolIndex = 0;
      _hoveredCoordinate = null;
    });
  }

  void _applyBucketToCoordinate(BoardCoordinate coordinate) {
    if (coordinate == _playerCoordinate &&
        (_spriteState == SpriteState.normal ||
            _spriteState == SpriteState.floating)) {
      setState(() {
        _spriteState = SpriteState.wet;
        _consumeSelectedTool();
        _collectPickupIfPlayerCanTakeCurrentTile();
        _selectedToolIndex = 0;
        _hoveredCoordinate = null;
      });
      return;
    }

    if (_currentComponentAt(coordinate) != BoardComponent.bomb ||
        !_bombTimers.containsKey(coordinate)) {
      return;
    }

    _bombTimers.remove(coordinate)?.cancel();
    setState(() {
      _armedBombs.remove(coordinate);
      _consumeSelectedTool();
      _selectedToolIndex = 0;
      _hoveredCoordinate = null;
    });
  }

  void _applyHammerToCoordinate(BoardCoordinate coordinate) {
    final component = _currentComponentAt(coordinate);
    final canHammerTool =
        component == BoardComponent.bomb ||
        _isHammerSmashableComponent(component);

    if (coordinate == _playerCoordinate &&
        _spriteState == SpriteState.floating &&
        canHammerTool) {
      if (component == BoardComponent.bomb) {
        setState(() {
          _consumeSelectedTool();
          _selectedToolIndex = 0;
          _hoveredCoordinate = null;
        });
        _explodeBomb(coordinate);
        return;
      }

      _showHammerSmashEffect(
        coordinate,
        _hammerSmashEffectForComponent(component!),
      );
      setState(() {
        _removeComponentAt(coordinate);
        _consumeSelectedTool();
        _selectedToolIndex = 0;
        _hoveredCoordinate = null;
      });
      _afterBoardStateChanged();
      return;
    }

    if (coordinate == _playerCoordinate && _spriteState == SpriteState.frozen) {
      setState(() {
        _spriteState = SpriteState.wet;
        _consumeSelectedTool();
        _selectedToolIndex = 0;
        _hoveredCoordinate = null;
      });
      return;
    }

    if (coordinate == _playerCoordinate &&
        _spriteState == SpriteState.floating) {
      setState(() {
        _spriteState = SpriteState.normal;
        _consumeSelectedTool();
        _collectPickupIfPlayerCanTakeCurrentTile();
        _selectedToolIndex = 0;
        _hoveredCoordinate = null;
      });
      return;
    }

    if (component == BoardComponent.bomb) {
      setState(() {
        _consumeSelectedTool();
        _selectedToolIndex = 0;
        _hoveredCoordinate = null;
      });
      _explodeBomb(coordinate);
      return;
    }

    if (!_isHammerSmashableComponent(component)) {
      return;
    }

    _showHammerSmashEffect(
      coordinate,
      _hammerSmashEffectForComponent(component!),
    );
    setState(() {
      _removeComponentAt(coordinate);
      _consumeSelectedTool();
      _selectedToolIndex = 0;
      _hoveredCoordinate = null;
    });
    _afterBoardStateChanged();
  }

  void _handleLaserHitOnPlayer() {
    if (_spriteState == SpriteState.floating) {
      return;
    }
    if (_spriteState == SpriteState.wet) {
      _spriteState = _spriteStateForCoordinate(
        _playerCoordinate,
        fallback: SpriteState.normal,
      );
      return;
    }
    _triggerGameOver();
  }

  void _syncSpriteStateWithCurrentTile() {
    final nextState = _spriteStateForCoordinate(
      _playerCoordinate,
      fallback: _spriteState,
    );
    if (nextState == _spriteState) {
      return;
    }
    _spriteState = nextState;
  }

  SpriteState _spriteStateForCoordinate(
    BoardCoordinate coordinate, {
    SpriteState? fallback,
  }) {
    final tileType = _tileTypes[coordinate] ?? BoardTileType.normal;
    return switch (tileType) {
      BoardTileType.freezePlate => SpriteState.frozen,
      BoardTileType.heatPlate =>
        fallback == SpriteState.wet ? SpriteState.normal : SpriteState.floating,
      BoardTileType.normal => fallback ?? SpriteState.normal,
    };
  }

  void _showExplosionEffect(Set<BoardCoordinate> coordinates) {
    _explosionEffectTimer?.cancel();
    if (!mounted) {
      return;
    }
    setState(() {
      _explosionTiles
        ..clear()
        ..addAll(coordinates);
    });
    _explosionEffectTimer = Timer(const Duration(milliseconds: 520), () {
      if (!mounted) {
        return;
      }
      setState(() {
        _explosionTiles.clear();
      });
    });
  }

  Iterable<BoardCoordinate> _adjacentCoordinates(BoardCoordinate center) sync* {
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if (dx == 0 && dy == 0) {
          continue;
        }
        final next = BoardCoordinate(center.x + dx, center.y + dy);
        if (_isInsideBoard(next)) {
          yield next;
        }
      }
    }
  }

  BoardComponent? _currentComponentAt(BoardCoordinate coordinate) {
    return _placedComponents[coordinate] ?? _boardComponents[coordinate];
  }

  void _removeComponentAt(BoardCoordinate coordinate) {
    final removedComponent = _currentComponentAt(coordinate);
    _laserHeatTimers.remove(coordinate)?.cancel();
    _fanHeatTimers.remove(coordinate)?.cancel();
    _laserBombPrimeTimers.remove(coordinate)?.cancel();
    _heatedLasers.remove(coordinate);
    _heatedFans.remove(coordinate);
    _primedLasers.remove(coordinate);
    _placedComponents.remove(coordinate);
    _placedBeamDirections.remove(coordinate);
    _boardComponents.remove(coordinate);
    _boardBeamDirections.remove(coordinate);
    _pickupComponents.remove(coordinate);
    _pickupBeamDirections.remove(coordinate);
    if (removedComponent == BoardComponent.laser) {
      unawaited(_audioController.playLaserBreak());
    }
  }

  HammerSmashEffect _hammerSmashEffectForComponent(BoardComponent component) {
    return switch (component) {
      BoardComponent.laser => HammerSmashEffect.laser,
      BoardComponent.fan => HammerSmashEffect.fan,
      BoardComponent.mirrorSlash => HammerSmashEffect.mirror,
      BoardComponent.mirrorBackslash => HammerSmashEffect.mirror,
      _ => HammerSmashEffect.mirror,
    };
  }

  void _showHammerSmashEffect(
    BoardCoordinate coordinate,
    HammerSmashEffect effect,
  ) {
    _hammerSmashEffectTimers.remove(coordinate)?.cancel();
    if (!mounted) {
      return;
    }
    setState(() {
      _hammerSmashEffects[coordinate] = effect;
    });
    _hammerSmashEffectTimers[coordinate] = Timer(
      const Duration(milliseconds: 420),
      () {
        _hammerSmashEffectTimers.remove(coordinate);
        if (!mounted) {
          return;
        }
        setState(() {
          _hammerSmashEffects.remove(coordinate);
        });
      },
    );
  }

  void _primeLaserForBombDestruction(BoardCoordinate coordinate) {
    if (_currentComponentAt(coordinate) != BoardComponent.laser ||
        _laserBombPrimeTimers.containsKey(coordinate)) {
      return;
    }

    _primedLasers.add(coordinate);
    _laserBombPrimeTimers[coordinate] = Timer(_laserBombPrimeDuration, () {
      _laserBombPrimeTimers.remove(coordinate);
      if (_currentComponentAt(coordinate) != BoardComponent.laser) {
        _primedLasers.remove(coordinate);
        return;
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _removeComponentAt(coordinate);
      });
      _afterBoardStateChanged();
    });
  }

  void _triggerGameOver() {
    if (_isGameOver) {
      return;
    }

    _isGameOver = true;
    _isPlayerDead = true;
    _showGameOverOverlay = false;
    _hoveredCoordinate = null;
    _gameOverOverlayTimer?.cancel();
    _deathController.forward(from: 0);
    _gameOverOverlayTimer = Timer(_deathController.duration!, () {
      if (!mounted || !_isGameOver) {
        return;
      }
      setState(() {
        _showGameOverOverlay = true;
      });
    });
  }

  void _showPassedDialog() {
    if (_isShowingPassedDialog) {
      return;
    }

    final passMessage = _randomPassMessage();
    _isShowingPassedDialog = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isRoundPassed) {
        _isShowingPassedDialog = false;
        return;
      }

      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return AlertDialog(
            key: const ValueKey('round-passed-overlay'),
            title: Text(_text('passed')),
            content: Text(passMessage),
            actions: [
              FilledButton(
                key: const ValueKey('passed-ok-button'),
                onPressed: () async {
                  Navigator.of(context).pop();
                  _isShowingPassedDialog = false;
                  await _nextRound();
                },
                child: Text(_text('ok')),
              ),
            ],
          );
        },
      );
    });
  }

  String _randomPassMessage() {
    if (_passMessageCatalog.entries.isEmpty) {
      return _language == AppLanguage.zh
          ? '\u505a\u5f97\u597d\uff0c\u7ee7\u7eed\u5411\u524d\u5427\u3002'
          : 'Well done. Keep going.';
    }
    final entry = _passMessageCatalog
        .entries[_random.nextInt(_passMessageCatalog.entries.length)];
    return entry.textFor(
      _language == AppLanguage.zh
          ? PassMessageLanguage.zh
          : PassMessageLanguage.en,
    );
  }

  void _showGameCompleteDialog() {
    if (_isShowingGameCompleteDialog) {
      return;
    }

    _isShowingGameCompleteDialog = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isRoundPassed) {
        _isShowingGameCompleteDialog = false;
        return;
      }

      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return AlertDialog(
            key: const ValueKey('game-complete-overlay'),
            title: Text(_text('allPassedTitle')),
            content: Text(_text('allPassedBody')),
            actions: [
              FilledButton(
                key: const ValueKey('game-complete-ok-button'),
                onPressed: () {
                  Navigator.of(context).pop();
                  _isShowingGameCompleteDialog = false;
                },
                child: Text(_text('ok')),
              ),
            ],
          );
        },
      );
    });
  }

  void _setHoveredCoordinate(BoardCoordinate? coordinate) {
    if (_isGameOver || _isRoundPassed) {
      if (_hoveredCoordinate == null) {
        return;
      }
      setState(() {
        _hoveredCoordinate = null;
      });
      return;
    }

    if (_hoveredCoordinate == coordinate) {
      return;
    }

    setState(() {
      _hoveredCoordinate = coordinate;
    });
  }

  void _openMenu() {
    showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          key: const ValueKey('language-menu-dialog'),
          title: Text(_text('language')),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(this.context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const RoundEditorPage(),
                  ),
                );
              },
              child: const Text('Editor'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _openRoundSelectDialog();
              },
              child: Text(_text('selectRound')),
            ),
            TextButton(
              onPressed: () {
                setState(() {
                  _isMuted = !_isMuted;
                });
                unawaited(_audioController.setMuted(_isMuted));
                Navigator.of(context).pop();
              },
              child: Text(_isMuted ? _text('unmute') : _text('mute')),
            ),
            TextButton(
              key: const ValueKey('language-zh-button'),
              onPressed: () {
                setState(() {
                  _language = AppLanguage.zh;
                });
                Navigator.of(context).pop();
              },
              child: const Text('\u4e2d\u6587'),
            ),
            FilledButton(
              key: const ValueKey('language-en-button'),
              onPressed: () {
                setState(() {
                  _language = AppLanguage.en;
                });
                Navigator.of(context).pop();
              },
              child: const Text('English'),
            ),
          ],
        );
      },
    );
  }

  void _openRoundSelectDialog() {
    final roundsFuture = _existingRoundNumbers();
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        var selectedRound = _roundNumber;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return FutureBuilder<List<int>>(
              future: roundsFuture,
              builder: (context, snapshot) {
                final isLoading =
                    snapshot.connectionState == ConnectionState.waiting;
                final rounds = snapshot.data ?? const <int>[];
                final isAndroid =
                    defaultTargetPlatform == TargetPlatform.android;
                final roundsPerColumn = isAndroid ? 5 : 15;
                final columnCount = rounds.isEmpty
                    ? 1
                    : ((rounds.length - 1) ~/ roundsPerColumn) + 1;
                final dialogWidth = min(
                  MediaQuery.of(context).size.width - 80,
                  columnCount * 116.0 + (columnCount - 1) * 8.0,
                );
                if (!rounds.contains(selectedRound) && rounds.isNotEmpty) {
                  selectedRound = rounds.first;
                }
                return AlertDialog(
                  key: const ValueKey('round-select-dialog'),
                  title: isAndroid
                      ? Row(
                          children: [
                            Expanded(child: Text(_text('selectRound'))),
                            const SizedBox(width: 8),
                            FilledButton.tonal(
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                minimumSize: const Size(0, 30),
                                textStyle: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              child: Text(_text('close')),
                            ),
                            const SizedBox(width: 6),
                            FilledButton(
                              onPressed: rounds.isEmpty
                                  ? null
                                  : () async {
                                      Navigator.of(dialogContext).pop();
                                      await _loadRound(
                                        selectedRound,
                                        allowFallback: false,
                                      );
                                    },
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                minimumSize: const Size(0, 30),
                                textStyle: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              child: const Text('Open'),
                            ),
                          ],
                        )
                      : Text(_text('selectRound')),
                  content: SizedBox(
                    width: dialogWidth,
                    child: isLoading
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        : rounds.isEmpty
                        ? Text(_text('noRoundsFound'))
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: List.generate(columnCount, (
                                  columnIndex,
                                ) {
                                  return Expanded(
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                        right: columnIndex == columnCount - 1
                                            ? 0
                                            : 8,
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: List.generate(roundsPerColumn, (
                                          rowIndex,
                                        ) {
                                          final roundIndex =
                                              columnIndex * roundsPerColumn +
                                              rowIndex;
                                          final round =
                                              roundIndex < rounds.length
                                              ? rounds[roundIndex]
                                              : null;
                                          final isAvailable = round != null;
                                          final isSelected =
                                              round == selectedRound;
                                          return Padding(
                                            padding: EdgeInsets.only(
                                              bottom:
                                                  rowIndex ==
                                                      roundsPerColumn - 1
                                                  ? 0
                                                  : 4,
                                            ),
                                            child: SizedBox(
                                              width: double.infinity,
                                              height: 30,
                                              child: !isAvailable
                                                  ? const SizedBox.shrink()
                                                  : FilledButton.tonal(
                                                      key: ValueKey(
                                                        'select-round-$round',
                                                      ),
                                                      style: FilledButton.styleFrom(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 8,
                                                              vertical: 6,
                                                            ),
                                                        backgroundColor:
                                                            isSelected
                                                            ? const Color(
                                                                0x22356859,
                                                              )
                                                            : null,
                                                        foregroundColor:
                                                            isSelected
                                                            ? const Color(
                                                                0xFF274C41,
                                                              )
                                                            : null,
                                                        shape: RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                10,
                                                              ),
                                                        ),
                                                      ),
                                                      onPressed: () {
                                                        setDialogState(() {
                                                          selectedRound = round;
                                                        });
                                                      },
                                                      child: Align(
                                                        alignment: Alignment
                                                            .centerLeft,
                                                        child: Text(
                                                          'Round $round',
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 13,
                                                              ),
                                                        ),
                                                      ),
                                                    ),
                                            ),
                                          );
                                        }),
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            ],
                          ),
                  ),
                  actions: isAndroid
                      ? null
                      : [
                          FilledButton.tonal(
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            child: Text(_text('close')),
                          ),
                          FilledButton(
                            onPressed: rounds.isEmpty
                                ? null
                                : () async {
                                    Navigator.of(dialogContext).pop();
                                    await _loadRound(
                                      selectedRound,
                                      allowFallback: false,
                                    );
                                  },
                            child: const Text('Open'),
                          ),
                        ],
                );
              },
            );
          },
        );
      },
    );
  }

  Future<List<int>> _existingRoundNumbers() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final keys = manifest.listAssets();

    final rounds = <int>{};
    final pattern = RegExp(r'^assets/rounds/round_(\d+)\.json$');
    for (final key in keys) {
      final match = pattern.firstMatch(key);
      if (match == null) {
        continue;
      }
      rounds.add(int.parse(match.group(1)!));
    }

    final list = rounds.toList()..sort();
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final roundConfig = _roundConfig;
    if (roundConfig == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final availableTools = _buildAvailableTools(_toolSlotsState);

    return Scaffold(
      body: Focus(
        autofocus: true,
        onKeyEvent: (node, event) => _handleKeyEvent(event),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1400),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const outerPadding = EdgeInsets.fromLTRB(12, 10, 12, 12);
                  const toolbarHeight = 104.0;
                  const boardToolbarGap = 4.0;
                  const boardAspectRatio = boardColumns / boardRows;
                  const boardPanelInnerPadding = 20.0;
                  final contentWidth =
                      constraints.maxWidth - outerPadding.horizontal;
                  final contentHeight =
                      constraints.maxHeight - outerPadding.vertical;
                  final isAndroidLandscape =
                      defaultTargetPlatform == TargetPlatform.android &&
                      constraints.maxWidth > constraints.maxHeight;

                  if (isAndroidLandscape) {
                    const sidePanelGap = 12.0;
                    const sidePanelWidth = 196.0;
                    final maxBoardWidthByHeight =
                        boardPanelInnerPadding +
                        boardAspectRatio *
                            max(0.0, contentHeight - boardPanelInnerPadding);
                    final boardWidth = min(
                      contentWidth - sidePanelWidth - sidePanelGap,
                      maxBoardWidthByHeight,
                    );
                    final boardInnerWidth = boardWidth - 20;
                    final tileExtent =
                        (boardInnerWidth - ((boardColumns - 1) * 2)) /
                        boardColumns;

                    return Padding(
                      padding: outerPadding,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: boardWidth,
                            child: _BoardPanel(
                              roundConfig: roundConfig,
                              toolSlots: _toolSlotsState,
                              toolSlotBeamDirections:
                                  _toolSlotBeamDirectionsState,
                              boardComponents: _boardComponents,
                              tileTypes: _tileTypes,
                              boardBeamDirections: _boardBeamDirections,
                              pickupComponents: _pickupComponents,
                              pickupBeamDirections: _pickupBeamDirections,
                              selectedToolIndex: _selectedToolIndex,
                              placedComponents: _placedComponents,
                              placedBeamDirections: _placedBeamDirections,
                              armedBombs: _armedBombs,
                              heatedLasers: _heatedLasers,
                              heatedFans: _heatedFans,
                              primedLasers: _primedLasers,
                              explosionTiles: _explosionTiles,
                              hammerSmashEffects: _hammerSmashEffects,
                              playerCoordinate: _playerCoordinate,
                              playerVisualBoardPosition:
                                  _playerVisualBoardPosition,
                              spriteState: _spriteState,
                              jumpAnimation: _jumpController,
                              deathAnimation: _deathController,
                              isGameOver: _isGameOver,
                              isPlayerDead: _isPlayerDead,
                              showGameOverOverlay: _showGameOverOverlay,
                              isRoundPassed: _isRoundPassed,
                              language: _language,
                              onTileTap: _handleBoardTap,
                              hoveredCoordinate: _hoveredCoordinate,
                              onTileHover: _setHoveredCoordinate,
                              availableTools: availableTools,
                            ),
                          ),
                          const SizedBox(width: sidePanelGap),
                          _ToolPanel(
                            roundNumber: _roundNumber,
                            width: sidePanelWidth,
                            height: contentHeight,
                            slotExtent: max(40, min(56, tileExtent)),
                            toolSlots: _toolSlotsState,
                            toolSlotBeamDirections:
                                _toolSlotBeamDirectionsState,
                            selectedToolIndex: _selectedToolIndex,
                            compact: false,
                            vertical: true,
                            onSelectTool: _selectTool,
                            onReplay: _replay,
                            onMenu: _openMenu,
                            availableTools: availableTools,
                            language: _language,
                          ),
                        ],
                      ),
                    );
                  }

                  final boardHeightLimit =
                      contentHeight - toolbarHeight - boardToolbarGap;
                  final maxBoardWidthByHeight =
                      boardPanelInnerPadding +
                      boardAspectRatio *
                          max(0.0, boardHeightLimit - boardPanelInnerPadding);
                  final boardWidth = min(contentWidth, maxBoardWidthByHeight);
                  final boardInnerWidth = boardWidth - 20;
                  final tileExtent =
                      (boardInnerWidth - ((boardColumns - 1) * 2)) /
                      boardColumns;
                  final compact = boardWidth < 980;

                  return Padding(
                    padding: outerPadding,
                    child: Column(
                      children: [
                        SizedBox(
                          width: boardWidth,
                          child: _BoardPanel(
                            roundConfig: roundConfig,
                            toolSlots: _toolSlotsState,
                            toolSlotBeamDirections:
                                _toolSlotBeamDirectionsState,
                            boardComponents: _boardComponents,
                            tileTypes: _tileTypes,
                            boardBeamDirections: _boardBeamDirections,
                            pickupComponents: _pickupComponents,
                            pickupBeamDirections: _pickupBeamDirections,
                            selectedToolIndex: _selectedToolIndex,
                            placedComponents: _placedComponents,
                            placedBeamDirections: _placedBeamDirections,
                            armedBombs: _armedBombs,
                            heatedLasers: _heatedLasers,
                            heatedFans: _heatedFans,
                            primedLasers: _primedLasers,
                            explosionTiles: _explosionTiles,
                            hammerSmashEffects: _hammerSmashEffects,
                            playerCoordinate: _playerCoordinate,
                            playerVisualBoardPosition:
                                _playerVisualBoardPosition,
                            spriteState: _spriteState,
                            jumpAnimation: _jumpController,
                            deathAnimation: _deathController,
                            isGameOver: _isGameOver,
                            isPlayerDead: _isPlayerDead,
                            showGameOverOverlay: _showGameOverOverlay,
                            isRoundPassed: _isRoundPassed,
                            language: _language,
                            onTileTap: _handleBoardTap,
                            hoveredCoordinate: _hoveredCoordinate,
                            onTileHover: _setHoveredCoordinate,
                            availableTools: availableTools,
                          ),
                        ),
                        const SizedBox(height: boardToolbarGap),
                        _ToolPanel(
                          roundNumber: _roundNumber,
                          width: boardWidth,
                          height: toolbarHeight,
                          slotExtent: tileExtent,
                          toolSlots: _toolSlotsState,
                          toolSlotBeamDirections: _toolSlotBeamDirectionsState,
                          selectedToolIndex: _selectedToolIndex,
                          compact: compact,
                          vertical: false,
                          onSelectTool: _selectTool,
                          onReplay: _replay,
                          onMenu: _openMenu,
                          availableTools: availableTools,
                          language: _language,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<bool> _loadRound(int roundNumber, {bool allowFallback = true}) async {
    final assetPath = 'assets/rounds/round_$roundNumber.json';
    var resolvedRoundNumber = roundNumber;
    String rawJson;
    try {
      rawJson = await rootBundle.loadString(assetPath);
    } on FlutterError {
      if (!allowFallback) {
        return false;
      }
      rawJson = await rootBundle.loadString('assets/rounds/round_1.json');
      resolvedRoundNumber = 1;
    }
    final roundConfig = RoundConfig.fromJson(
      jsonDecode(rawJson) as Map<String, dynamic>,
    );
    if (!mounted) {
      return false;
    }
    setState(() {
      _roundConfig = roundConfig;
      _roundNumber = resolvedRoundNumber;
    });
    _resetRoundState();
    _showRoundIntroDialog();
    return true;
  }

  void _showRoundIntroDialog() {
    final roundConfig = _roundConfig;
    if (roundConfig == null || _isShowingRoundIntro) {
      return;
    }

    _isShowingRoundIntro = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _isShowingRoundIntro = false;
        return;
      }

      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return AlertDialog(
            key: const ValueKey('round-intro-overlay'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _roundIntroTitle(roundConfig),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 16),
                Text(_hintText(roundConfig)),
              ],
            ),
            actions: [
              FilledButton(
                key: const ValueKey('round-intro-ok-button'),
                onPressed: () {
                  _isShowingRoundIntro = false;
                  Navigator.of(context).pop();
                },
                child: Text(_text('ok')),
              ),
            ],
          );
        },
      );
    });
  }

  String _roundIntroTitle(RoundConfig roundConfig) {
    if (_language == AppLanguage.zh) {
      return '\u7b2c$_roundNumber\u5173 ${roundConfig.titleFor(_language)}';
    }
    return 'Round $_roundNumber: ${roundConfig.titleFor(_language)}';
  }

  String _hintText(RoundConfig roundConfig) {
    final prefix = _language == AppLanguage.zh
        ? '\u63d0\u793a\uff1a'
        : 'Hint: ';
    return '$prefix${roundConfig.hintFor(_language)}';
  }

  String _text(String key) {
    final isZh = _language == AppLanguage.zh;
    return switch (key) {
      'passed' => isZh ? '\u8fc7\u5173' : 'Passed',
      'replay' => isZh ? '\u91cd\u73a9' : 'Replay',
      'next' => isZh ? '\u4e0b\u4e00\u5173' : 'Next',
      'menu' => isZh ? '\u83dc\u5355' : 'Menu',
      'language' => isZh ? '\u8bed\u8a00' : 'Language',
      'mute' => isZh ? '\u9759\u97f3' : 'Mute',
      'unmute' => isZh ? '\u53d6\u6d88\u9759\u97f3' : 'Unmute',
      'selectRound' => isZh ? '\u9009\u62e9\u5173\u5361' : 'Select Round',
      'noRoundsFound' =>
        isZh
            ? '\u672a\u627e\u5230\u53ef\u7528\u5173\u5361'
            : 'No rounds found.',
      'ok' => 'OK',
      'close' => isZh ? '\u5173\u95ed' : 'Close',
      'gameOver' => 'Game Over',
      'allPassedTitle' =>
        isZh ? '\u5168\u90e8\u901a\u5173' : 'All Rounds Cleared',
      'allPassedBody' =>
        isZh
            ? '\u606d\u559c\uff0c\u4f60\u5df2\u7ecf\u5b8c\u6210\u5168\u90e8\u5173\u5361\u3002'
            : 'Congratulations. You have completed every round.',
      'currentModeMove' =>
        isZh
            ? '\u5f53\u524d\u6a21\u5f0f\uff1a\u79fb\u52a8'
            : 'Current Mode: Move',
      'currentTool' =>
        isZh ? '\u5f53\u524d\u5de5\u5177\uff1a' : 'Current Tool: ',
      _ => key,
    };
  }
}

class _TargetMarker extends StatelessWidget {
  const _TargetMarker();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        key: const ValueKey('target-marker'),
        width: 60,
        height: 60,
        child: _AnimatedAssetFrames(
          assetPaths: _targetAnimationFrames,
          duration: const Duration(milliseconds: 920),
        ),
      ),
    );
  }
}

class _BoardPanel extends StatelessWidget {
  const _BoardPanel({
    required this.roundConfig,
    required this.toolSlots,
    required this.toolSlotBeamDirections,
    required this.boardComponents,
    required this.tileTypes,
    required this.boardBeamDirections,
    required this.pickupComponents,
    required this.pickupBeamDirections,
    required this.selectedToolIndex,
    required this.placedComponents,
    required this.placedBeamDirections,
    required this.armedBombs,
    required this.heatedLasers,
    required this.heatedFans,
    required this.primedLasers,
    required this.explosionTiles,
    required this.hammerSmashEffects,
    required this.playerCoordinate,
    required this.playerVisualBoardPosition,
    required this.spriteState,
    required this.jumpAnimation,
    required this.deathAnimation,
    required this.isGameOver,
    required this.isPlayerDead,
    required this.showGameOverOverlay,
    required this.isRoundPassed,
    required this.language,
    required this.onTileTap,
    required this.hoveredCoordinate,
    required this.onTileHover,
    required this.availableTools,
  });

  final RoundConfig roundConfig;
  final List<BoardComponent?> toolSlots;
  final Map<int, BeamDirection> toolSlotBeamDirections;
  final Map<BoardCoordinate, BoardComponent> boardComponents;
  final Map<BoardCoordinate, BoardTileType> tileTypes;
  final Map<BoardCoordinate, BeamDirection> boardBeamDirections;
  final Map<BoardCoordinate, BoardComponent> pickupComponents;
  final Map<BoardCoordinate, BeamDirection> pickupBeamDirections;
  final int selectedToolIndex;
  final Map<BoardCoordinate, BoardComponent> placedComponents;
  final Map<BoardCoordinate, BeamDirection> placedBeamDirections;
  final Set<BoardCoordinate> armedBombs;
  final Set<BoardCoordinate> heatedLasers;
  final Set<BoardCoordinate> heatedFans;
  final Set<BoardCoordinate> primedLasers;
  final Set<BoardCoordinate> explosionTiles;
  final Map<BoardCoordinate, HammerSmashEffect> hammerSmashEffects;
  final BoardCoordinate playerCoordinate;
  final Offset? playerVisualBoardPosition;
  final SpriteState spriteState;
  final Animation<double> jumpAnimation;
  final Animation<double> deathAnimation;
  final bool isGameOver;
  final bool isPlayerDead;
  final bool showGameOverOverlay;
  final bool isRoundPassed;
  final AppLanguage language;
  final Future<void> Function(BoardCoordinate coordinate) onTileTap;
  final BoardCoordinate? hoveredCoordinate;
  final ValueChanged<BoardCoordinate?> onTileHover;
  final Set<int> availableTools;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFF24473D),
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [
              BoxShadow(
                color: Color(0x22000000),
                blurRadius: 24,
                offset: Offset(0, 16),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: AspectRatio(
              aspectRatio: boardColumns / boardRows,
              child: _BoardGrid(
                roundConfig: roundConfig,
                toolSlots: toolSlots,
                toolSlotBeamDirections: toolSlotBeamDirections,
                boardComponents: boardComponents,
                tileTypes: tileTypes,
                boardBeamDirections: boardBeamDirections,
                pickupComponents: pickupComponents,
                pickupBeamDirections: pickupBeamDirections,
                selectedToolIndex: selectedToolIndex,
                placedComponents: placedComponents,
                placedBeamDirections: placedBeamDirections,
                armedBombs: armedBombs,
                heatedLasers: heatedLasers,
                heatedFans: heatedFans,
                primedLasers: primedLasers,
                explosionTiles: explosionTiles,
                hammerSmashEffects: hammerSmashEffects,
                playerCoordinate: playerCoordinate,
                playerVisualBoardPosition: playerVisualBoardPosition,
                spriteState: spriteState,
                jumpAnimation: jumpAnimation,
                deathAnimation: deathAnimation,
                isGameOver: isGameOver,
                isPlayerDead: isPlayerDead,
                isRoundPassed: isRoundPassed,
                onTileTap: onTileTap,
                hoveredCoordinate: hoveredCoordinate,
                onTileHover: onTileHover,
                availableTools: availableTools,
              ),
            ),
          ),
        ),
        if (showGameOverOverlay)
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Container(
                  key: const ValueKey('game-over-overlay'),
                  constraints: const BoxConstraints(maxWidth: 220),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDF7EC),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33000000),
                        blurRadius: 30,
                        offset: Offset(0, 16),
                      ),
                    ],
                    border: Border.all(
                      color: const Color(0xFF24473D),
                      width: 2,
                    ),
                  ),
                  child: const Text(
                    'Game Over',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF20352C),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _BoardGrid extends StatelessWidget {
  const _BoardGrid({
    required this.roundConfig,
    required this.toolSlots,
    required this.toolSlotBeamDirections,
    required this.boardComponents,
    required this.tileTypes,
    required this.boardBeamDirections,
    required this.pickupComponents,
    required this.pickupBeamDirections,
    required this.selectedToolIndex,
    required this.placedComponents,
    required this.placedBeamDirections,
    required this.armedBombs,
    required this.heatedLasers,
    required this.heatedFans,
    required this.primedLasers,
    required this.explosionTiles,
    required this.hammerSmashEffects,
    required this.playerCoordinate,
    required this.playerVisualBoardPosition,
    required this.spriteState,
    required this.jumpAnimation,
    required this.deathAnimation,
    required this.isGameOver,
    required this.isPlayerDead,
    required this.isRoundPassed,
    required this.onTileTap,
    required this.hoveredCoordinate,
    required this.onTileHover,
    required this.availableTools,
  });

  final RoundConfig roundConfig;
  final List<BoardComponent?> toolSlots;
  final Map<int, BeamDirection> toolSlotBeamDirections;
  final Map<BoardCoordinate, BoardComponent> boardComponents;
  final Map<BoardCoordinate, BoardTileType> tileTypes;
  final Map<BoardCoordinate, BeamDirection> boardBeamDirections;
  final Map<BoardCoordinate, BoardComponent> pickupComponents;
  final Map<BoardCoordinate, BeamDirection> pickupBeamDirections;
  final int selectedToolIndex;
  final Map<BoardCoordinate, BoardComponent> placedComponents;
  final Map<BoardCoordinate, BeamDirection> placedBeamDirections;
  final Set<BoardCoordinate> armedBombs;
  final Set<BoardCoordinate> heatedLasers;
  final Set<BoardCoordinate> heatedFans;
  final Set<BoardCoordinate> primedLasers;
  final Set<BoardCoordinate> explosionTiles;
  final Map<BoardCoordinate, HammerSmashEffect> hammerSmashEffects;
  final BoardCoordinate playerCoordinate;
  final Offset? playerVisualBoardPosition;
  final SpriteState spriteState;
  final Animation<double> jumpAnimation;
  final Animation<double> deathAnimation;
  final bool isGameOver;
  final bool isPlayerDead;
  final bool isRoundPassed;
  final Future<void> Function(BoardCoordinate coordinate) onTileTap;
  final BoardCoordinate? hoveredCoordinate;
  final ValueChanged<BoardCoordinate?> onTileHover;
  final Set<int> availableTools;

  @override
  Widget build(BuildContext context) {
    final allComponents = {...boardComponents, ...placedComponents};
    final beamDirections = {...boardBeamDirections, ...placedBeamDirections};
    final beamTiles = _computeBeamTiles(allComponents, beamDirections);
    final selectedTool = availableTools.contains(selectedToolIndex)
        ? toolSlots[selectedToolIndex]
        : null;
    final previewComponent = selectedTool;

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 2.0;
        final cellWidth =
            (constraints.maxWidth - spacing * (boardColumns - 1)) /
            boardColumns;
        final cellHeight =
            (constraints.maxHeight - spacing * (boardRows - 1)) / boardRows;
        return Stack(
          children: [
            GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              itemCount: boardRows * boardColumns,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: boardColumns,
                crossAxisSpacing: spacing,
                mainAxisSpacing: spacing,
              ),
              itemBuilder: (context, index) {
                final row = index ~/ boardColumns;
                final column = index % boardColumns;
                final coordinate = BoardCoordinate(column, row);
                final component = allComponents[coordinate];
                final pickupComponent = pickupComponents[coordinate];
                final tileType = tileTypes[coordinate] ?? BoardTileType.normal;
                final beamTrace = beamTiles[coordinate];
                final hasPlayer =
                    playerVisualBoardPosition == null &&
                    coordinate == playerCoordinate;
                final isTarget = coordinate == roundConfig.target;
                final isHoverPreview =
                    !isGameOver &&
                    !isRoundPassed &&
                    previewComponent != null &&
                    hoveredCoordinate == coordinate;
                final isPreviewTile =
                    isHoverPreview &&
                    _canUseToolOnCoordinate(
                      tool: previewComponent,
                      coordinate: coordinate,
                      playerCoordinate: playerCoordinate,
                      spriteState: spriteState,
                      armedBombs: armedBombs,
                      boardComponents: boardComponents,
                      tileTypes: tileTypes,
                      pickupComponents: pickupComponents,
                      placedComponents: placedComponents,
                    );

                return MouseRegion(
                  key: ValueKey('board-cell-$row-$column'),
                  onEnter: (_) => onTileHover(coordinate),
                  onExit: (_) => onTileHover(null),
                  child: GestureDetector(
                    onTap: () => onTileTap(coordinate),
                    child: Container(
                      decoration: _tileDecoration(
                        tileType,
                        hasPickup: pickupComponent != null,
                        isPreviewTile: isHoverPreview,
                        isValidPreviewTile: isPreviewTile,
                      ),
                      child: Stack(
                        children: [
                          if (beamTrace != null && pickupComponent == null)
                            _BeamOverlay(trace: beamTrace),
                          if (explosionTiles.contains(coordinate))
                            const Positioned.fill(child: _ExplosionBurst()),
                          if (hammerSmashEffects[coordinate]
                              case final hammerSmashEffect?)
                            Positioned.fill(
                              child: _HammerSmashOverlay(
                                effect: hammerSmashEffect,
                                overlayKey: ValueKey(
                                  'hammer-smash-${hammerSmashEffect.name}-${coordinate.x}-${coordinate.y}',
                                ),
                              ),
                            ),
                          if (isTarget) const _TargetMarker(),
                          if (component != null)
                            Center(
                              child: _BoardComponentView(
                                coordinate: coordinate,
                                component: component,
                                beamDirection: beamDirections[coordinate],
                                isArmedBomb: armedBombs.contains(coordinate),
                                isHeatedLaser: heatedLasers.contains(
                                  coordinate,
                                ),
                                isHeatedFan: heatedFans.contains(coordinate),
                                isPrimedLaser: primedLasers.contains(
                                  coordinate,
                                ),
                              ),
                            ),
                          if ((component == BoardComponent.laser ||
                                  component == BoardComponent.mirrorSlash ||
                                  component ==
                                      BoardComponent.mirrorBackslash) &&
                              beamTrace != null)
                            _BeamOverlay(trace: beamTrace),
                          if (pickupComponent != null)
                            Center(
                              child: _BoardComponentView(
                                coordinate: coordinate,
                                component: pickupComponent,
                                beamDirection: pickupBeamDirections[coordinate],
                                isPickup: true,
                              ),
                            ),
                          if (pickupComponent != null)
                            const Positioned.fill(
                              child: IgnorePointer(
                                child: CustomPaint(
                                  painter: _DashedRoundedRectPainter(
                                    color: Color(0xFF2E8B57),
                                    strokeWidth: 2,
                                    dashLength: 7,
                                    gapLength: 5,
                                    radius: 8,
                                    inset: 2,
                                  ),
                                ),
                              ),
                            ),
                          if (pickupComponent != null && beamTrace != null)
                            _BeamOverlay(trace: beamTrace),
                          if (hasPlayer)
                            Center(
                              child: _PlayerView(
                                coordinate: coordinate,
                                state: spriteState,
                                jumpAnimation: jumpAnimation,
                                deathAnimation: deathAnimation,
                                isDead: isPlayerDead,
                              ),
                            ),
                          if (isHoverPreview)
                            Center(
                              child: Opacity(
                                opacity: isPreviewTile ? 0.55 : 0.26,
                                child: _BoardComponentView(
                                  coordinate: coordinate,
                                  component: previewComponent,
                                  beamDirection:
                                      toolSlotBeamDirections[selectedToolIndex],
                                  isPreview: true,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            if (playerVisualBoardPosition != null)
              Positioned(
                left: playerVisualBoardPosition!.dx * (cellWidth + spacing),
                top: playerVisualBoardPosition!.dy * (cellHeight + spacing),
                width: cellWidth,
                height: cellHeight,
                child: IgnorePointer(
                  child: Center(
                    child: _PlayerView(
                      coordinate: playerCoordinate,
                      state: spriteState,
                      jumpAnimation: jumpAnimation,
                      deathAnimation: deathAnimation,
                      isDead: isPlayerDead,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class BeamTrace {
  BeamTrace(Iterable<BeamDirection> sides) : _sides = {...sides};

  final Set<BeamDirection> _sides;

  Set<BeamDirection> get sides => _sides;

  int get connectionCount => _sides.length;

  bool hasSide(BeamDirection side) => _sides.contains(side);

  void addSide(BeamDirection side) {
    _sides.add(side);
  }

  bool get isStraightVertical =>
      connectionCount == 2 &&
      hasSide(BeamDirection.up) &&
      hasSide(BeamDirection.down);

  bool get isStraightHorizontal =>
      connectionCount == 2 &&
      hasSide(BeamDirection.left) &&
      hasSide(BeamDirection.right);

  bool get isSimpleTurn =>
      connectionCount == 2 && !isStraightVertical && !isStraightHorizontal;
}

BeamDirection _oppositeDirection(BeamDirection direction) {
  return switch (direction) {
    BeamDirection.up => BeamDirection.down,
    BeamDirection.right => BeamDirection.left,
    BeamDirection.down => BeamDirection.up,
    BeamDirection.left => BeamDirection.right,
  };
}

const double _beamThicknessFactor = 0.09;

class _BeamOverlay extends StatelessWidget {
  const _BeamOverlay({required this.trace});

  final BeamTrace trace;

  @override
  Widget build(BuildContext context) {
    if (trace.isStraightVertical) {
      return _BeamFullSegment(
        isVertical: true,
        beamKey: const ValueKey('laser-beam-vertical'),
      );
    }
    if (trace.isStraightHorizontal) {
      return _BeamFullSegment(
        isVertical: false,
        beamKey: const ValueKey('laser-beam-horizontal'),
      );
    }

    final orderedSides = [
      BeamDirection.up,
      BeamDirection.right,
      BeamDirection.down,
      BeamDirection.left,
    ].where(trace.hasSide).toList();

    return Stack(
      children: [
        for (var index = 0; index < orderedSides.length; index++)
          _BeamHalfSegment(
            direction: orderedSides[index],
            beamKey: trace.isSimpleTurn && index == 0
                ? const ValueKey('laser-beam-bent')
                : null,
          ),
      ],
    );
  }
}

class _BeamFullSegment extends StatelessWidget {
  const _BeamFullSegment({required this.isVertical, this.beamKey});

  final bool isVertical;
  final Key? beamKey;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FractionallySizedBox(
        widthFactor: isVertical ? _beamThicknessFactor : 1,
        heightFactor: isVertical ? 1 : _beamThicknessFactor,
        child: _AnimatedBeamSegment(beamKey: beamKey),
      ),
    );
  }
}

class _BeamHalfSegment extends StatelessWidget {
  const _BeamHalfSegment({required this.direction, this.beamKey});

  final BeamDirection direction;
  final Key? beamKey;

  @override
  Widget build(BuildContext context) {
    final isVertical =
        direction == BeamDirection.up || direction == BeamDirection.down;

    return Align(
      alignment: switch (direction) {
        BeamDirection.up => Alignment.topCenter,
        BeamDirection.right => Alignment.centerRight,
        BeamDirection.down => Alignment.bottomCenter,
        BeamDirection.left => Alignment.centerLeft,
      },
      child: FractionallySizedBox(
        widthFactor: isVertical ? _beamThicknessFactor : 0.5,
        heightFactor: isVertical ? 0.5 : _beamThicknessFactor,
        child: _AnimatedBeamSegment(beamKey: beamKey),
      ),
    );
  }
}

class _AnimatedBeamSegment extends StatefulWidget {
  const _AnimatedBeamSegment({this.beamKey});

  final Key? beamKey;

  @override
  State<_AnimatedBeamSegment> createState() => _AnimatedBeamSegmentState();
}

class _AnimatedBeamSegmentState extends State<_AnimatedBeamSegment>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 720),
  )..repeat(reverse: true);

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
        final glow = lerpDouble(3, 7, _controller.value)!;
        final opacity = lerpDouble(0.78, 1.0, _controller.value)!;
        return Opacity(
          opacity: opacity,
          child: DecoratedBox(
            key: widget.beamKey,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFFB7FF67),
                  Color.lerp(
                    const Color(0xFF68FF6C),
                    const Color(0xFFD9FF9A),
                    _controller.value,
                  )!,
                  const Color(0xFF2FCC5A),
                ],
              ),
              borderRadius: BorderRadius.circular(999),
              boxShadow: [
                BoxShadow(color: const Color(0xAA7DFF7A), blurRadius: glow),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BoardComponentView extends StatelessWidget {
  const _BoardComponentView({
    required this.coordinate,
    required this.component,
    this.beamDirection,
    this.isArmedBomb = false,
    this.isHeatedLaser = false,
    this.isHeatedFan = false,
    this.isPrimedLaser = false,
    this.isPickup = false,
    this.isPreview = false,
  });

  final BoardCoordinate coordinate;
  final BoardComponent component;
  final BeamDirection? beamDirection;
  final bool isArmedBomb;
  final bool isHeatedLaser;
  final bool isHeatedFan;
  final bool isPrimedLaser;
  final bool isPickup;
  final bool isPreview;

  @override
  Widget build(BuildContext context) {
    final baseColor = switch (component) {
      BoardComponent.wall =>
        isPickup ? const Color(0xFF9ED5F5) : const Color(0xFF5B5148),
      BoardComponent.laser =>
        isPrimedLaser
            ? const Color(0xFFD94A3A)
            : (isHeatedLaser
                  ? const Color(0xFFE97B43)
                  : const Color(0xFF285C8E)),
      BoardComponent.fan =>
        isHeatedFan ? const Color(0xFFD88566) : const Color(0xFFD6E6EC),
      BoardComponent.mirrorSlash => const Color(0xFFD9F0FF),
      BoardComponent.mirrorBackslash => const Color(0xFFE7E1FF),
      BoardComponent.bomb =>
        isArmedBomb ? const Color(0xFFE85D4B) : const Color(0xFF4B5058),
      BoardComponent.torch => const Color(0xFFF7B04D),
      BoardComponent.bucket => const Color(0xFFAED7F8),
      BoardComponent.hammer => const Color(0xFFDCDCDC),
      BoardComponent.wrenchClockwise => const Color(0xFFD7E6E1),
      BoardComponent.wrenchCounterClockwise => const Color(0xFFD7E6E1),
    };

    final borderColor = isPickup
        ? const Color(0xFF1F7AC9)
        : switch (component) {
            BoardComponent.wall => const Color(0xFF2E2924),
            BoardComponent.laser =>
              isPrimedLaser
                  ? const Color(0xFF7A1D14)
                  : (isHeatedLaser
                        ? const Color(0xFF8A2900)
                        : const Color(0xFF123552)),
            BoardComponent.fan =>
              isHeatedFan ? const Color(0xFF8A3C1A) : const Color(0xFF67818C),
            BoardComponent.mirrorSlash => const Color(0xFF7AA9C7),
            BoardComponent.mirrorBackslash => const Color(0xFF7B6BC7),
            BoardComponent.bomb => const Color(0xFF262A31),
            BoardComponent.torch => const Color(0xFFA04A12),
            BoardComponent.bucket => const Color(0xFF2D678E),
            BoardComponent.hammer => const Color(0xFF575757),
            BoardComponent.wrenchClockwise => const Color(0xFF5E716A),
            BoardComponent.wrenchCounterClockwise => const Color(0xFF5E716A),
          };

    final glyphColor = component == BoardComponent.laser
        ? Colors.white
        : component == BoardComponent.fan
        ? const Color(0xFF39515B)
        : component == BoardComponent.bomb
        ? Colors.white
        : component == BoardComponent.torch
        ? const Color(0xFF5A2300)
        : component == BoardComponent.bucket
        ? const Color(0xFF234B68)
        : component == BoardComponent.hammer
        ? const Color(0xFF434343)
        : component == BoardComponent.mirrorBackslash
        ? const Color(0xFF4C4294)
        : component == BoardComponent.mirrorSlash
        ? const Color(0xFF2C556B)
        : const Color(0xFFF6EEDF);

    final key = ValueKey(
      '${isPreview ? 'preview' : 'component'}-${component.name}-${coordinate.x}-${coordinate.y}',
    );

    final content = LayoutBuilder(
      builder: (context, constraints) {
        final tileExtent = min(constraints.maxWidth, constraints.maxHeight);
        final boxSize = component == BoardComponent.wall
            ? tileExtent
            : tileExtent * (isPickup ? 0.78 : 0.92);
        final glyphSize = boxSize * 0.66;

        return SizedBox(
          key: key,
          width: boxSize,
          height: boxSize,
          child: Stack(
            children: [
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: baseColor,
                    borderRadius: BorderRadius.circular(boxSize * 0.2),
                    border: Border.all(
                      color: borderColor,
                      width: max(1.5, boxSize * 0.06),
                    ),
                  ),
                  child: Center(
                    child: _ComponentGlyph(
                      component: component,
                      beamDirection: beamDirection,
                      color: glyphColor,
                      size: glyphSize,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (component == BoardComponent.fan) {
      if (isHeatedFan) {
        return _HeatedFanView(child: content);
      }
      return content;
    }
    if (component != BoardComponent.laser) {
      return content;
    }

    Widget result = content;
    if (isHeatedLaser) {
      result = _HeatedLaserView(child: result);
    }
    if (isPrimedLaser) {
      result = _PrimedLaserView(child: result);
    }
    return result;
  }
}

class _HeatedLaserView extends StatefulWidget {
  const _HeatedLaserView({required this.child});

  final Widget child;

  @override
  State<_HeatedLaserView> createState() => _HeatedLaserViewState();
}

class _HeatedLaserViewState extends State<_HeatedLaserView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat(reverse: true);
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
      child: widget.child,
      builder: (context, child) {
        final t = _controller.value;
        return Transform.scale(
          scale: 1 + (t * 0.08),
          child: DecoratedBox(
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: const Color(
                    0x88FF7A2F,
                  ).withValues(alpha: 0.35 + (t * 0.35)),
                  blurRadius: 8 + (t * 10),
                  spreadRadius: 1 + (t * 1.5),
                ),
              ],
            ),
            child: child,
          ),
        );
      },
    );
  }
}

class _HeatedFanView extends StatefulWidget {
  const _HeatedFanView({required this.child});

  final Widget child;

  @override
  State<_HeatedFanView> createState() => _HeatedFanViewState();
}

class _HeatedFanViewState extends State<_HeatedFanView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = _controller.value;
        return Transform.scale(
          scale: 1 + (t * 0.05),
          child: DecoratedBox(
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: const Color(
                    0xAAFF7A3D,
                  ).withValues(alpha: 0.35 + (t * 0.45)),
                  blurRadius: 8 + (t * 8),
                  spreadRadius: 1 + (t * 2),
                ),
              ],
            ),
            child: child,
          ),
        );
      },
    );
  }
}

class _PrimedLaserView extends StatefulWidget {
  const _PrimedLaserView({required this.child});

  final Widget child;

  @override
  State<_PrimedLaserView> createState() => _PrimedLaserViewState();
}

class _PrimedLaserViewState extends State<_PrimedLaserView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = _controller.value;
        return Transform.scale(
          scale: 1 + (t * 0.035),
          child: DecoratedBox(
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: const Color(
                    0xBFFF4D3A,
                  ).withValues(alpha: 0.50 + (t * 0.35)),
                  blurRadius: 10 + (t * 10),
                  spreadRadius: 2 + (t * 2),
                ),
              ],
            ),
            child: child,
          ),
        );
      },
    );
  }
}

class _PlayerView extends StatelessWidget {
  const _PlayerView({
    required this.coordinate,
    required this.state,
    required this.jumpAnimation,
    required this.deathAnimation,
    required this.isDead,
  });

  final BoardCoordinate coordinate;
  final SpriteState state;
  final Animation<double> jumpAnimation;
  final Animation<double> deathAnimation;
  final bool isDead;

  @override
  Widget build(BuildContext context) {
    final body = _playerBodyForState(state, coordinate);
    if (!isDead &&
        (state == SpriteState.frozen || state == SpriteState.floating)) {
      return body;
    }

    final animation = isDead ? deathAnimation : jumpAnimation;

    return AnimatedBuilder(
      animation: animation,
      child: body,
      builder: (context, child) {
        final verticalOffset = isDead
            ? lerpDouble(0, -10, deathAnimation.value)!
            : lerpDouble(4, -6, jumpAnimation.value)!;
        final scale = isDead ? lerpDouble(1, 0.35, deathAnimation.value)! : 1.0;
        final opacity = isDead
            ? lerpDouble(1, 0.2, deathAnimation.value)!
            : 1.0;
        final rotation = isDead ? deathAnimation.value * 1.4 : 0.0;

        return Transform.translate(
          offset: Offset(0, verticalOffset),
          child: Transform.rotate(
            angle: rotation,
            child: Transform.scale(
              scale: scale,
              child: Opacity(opacity: opacity, child: child),
            ),
          ),
        );
      },
    );
  }
}

Widget _playerBodyForState(SpriteState state, BoardCoordinate coordinate) {
  final (overlayColor, badgeIcon, badgeColor) = switch (state) {
    SpriteState.normal => (Colors.transparent, null, null),
    SpriteState.wet => (
      const Color(0x442A95D8),
      Icons.water_drop_rounded,
      const Color(0xFFE4F6FF),
    ),
    SpriteState.frozen => (
      const Color(0x8898DEFF),
      Icons.ac_unit_rounded,
      const Color(0xFFF4FBFF),
    ),
    SpriteState.floating => (
      const Color(0x66FFD38F),
      Icons.air_rounded,
      const Color(0xFFFFFAF0),
    ),
  };

  return SizedBox(
    key: ValueKey('player-${coordinate.x}-${coordinate.y}'),
    width: 74,
    height: 74,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Container(
          decoration: const BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Color(0x332F2215),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: const SizedBox(
            width: 74,
            height: 74,
            child: _AnimatedSpriteView(),
          ),
        ),
        if (overlayColor != Colors.transparent)
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: overlayColor,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        if (state == SpriteState.frozen)
          const SizedBox(width: 74, height: 74, child: _FrozenSpriteEffect()),
        if (state == SpriteState.floating)
          const SizedBox(width: 74, height: 74, child: _FloatingSpriteEffect()),
        if (badgeIcon != null)
          Positioned(
            right: 1,
            bottom: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: state == SpriteState.frozen
                    ? const Color(0xCC6AB8FF)
                    : state == SpriteState.floating
                    ? const Color(0xCCFFB85C)
                    : const Color(0xAA2A95D8),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color:
                        (state == SpriteState.frozen
                                ? const Color(0xAA7CD0FF)
                                : state == SpriteState.floating
                                ? const Color(0xAAFFB347)
                                : const Color(0x882A95D8))
                            .withValues(alpha: 0.7),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(badgeIcon, size: 16, color: badgeColor),
              ),
            ),
          ),
      ],
    ),
  );
}

class _AnimatedSpriteView extends StatefulWidget {
  const _AnimatedSpriteView();

  @override
  State<_AnimatedSpriteView> createState() => _AnimatedSpriteViewState();
}

class _AnimatedSpriteViewState extends State<_AnimatedSpriteView>
    with SingleTickerProviderStateMixin {
  static const List<(double, double, double, double)> _frames = [
    (-0.58, 1.00, -0.03, 0),
    (-0.34, 0.98, -0.015, -2),
    (-0.12, 0.96, -0.005, -3),
    (0.08, 0.95, 0.0, -2),
    (0.28, 0.97, 0.015, 0),
    (0.54, 1.00, 0.03, 2),
    (0.22, 0.98, 0.015, 3),
    (-0.18, 0.96, -0.01, 1),
  ];

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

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
        final frameIndex = min(
          _frames.length - 1,
          (_controller.value * _frames.length).floor(),
        );
        final (rotationY, scale, rotationZ, lift) = _frames[frameIndex];
        return Transform.translate(
          offset: Offset(0, lift),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.002)
              ..rotateY(rotationY)
              ..rotateZ(rotationZ)
              ..scaleByDouble(scale, 1.0, 1.0, 1.0),
            child: Image.asset(
              'assets/images/sprite.png',
              width: 74,
              height: 74,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
          ),
        );
      },
    );
  }
}

class _FrozenSpriteEffect extends StatelessWidget {
  const _FrozenSpriteEffect();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 74,
          height: 74,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFBEE9FF), width: 3),
            boxShadow: const [
              BoxShadow(
                color: Color(0x6676D0FF),
                blurRadius: 14,
                spreadRadius: 2,
              ),
            ],
            gradient: const RadialGradient(
              colors: [Color(0x00EAF9FF), Color(0x55B6EAFF), Color(0x88A1D9FF)],
              stops: [0.38, 0.72, 1],
            ),
          ),
        ),
        const Positioned(
          left: 7,
          top: 9,
          child: Icon(
            Icons.ac_unit_rounded,
            size: 13,
            color: Color(0xFFF4FBFF),
          ),
        ),
        const Positioned(
          right: 9,
          top: 14,
          child: Icon(
            Icons.ac_unit_rounded,
            size: 11,
            color: Color(0xFFE8F7FF),
          ),
        ),
        const Positioned(
          left: 10,
          bottom: 14,
          child: Icon(
            Icons.ac_unit_rounded,
            size: 10,
            color: Color(0xFFDDF3FF),
          ),
        ),
      ],
    );
  }
}

class _FloatingSpriteEffect extends StatelessWidget {
  const _FloatingSpriteEffect();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 74,
          height: 74,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFFFE0A2), width: 3),
            boxShadow: const [
              BoxShadow(
                color: Color(0x88FFB347),
                blurRadius: 16,
                spreadRadius: 3,
              ),
            ],
            gradient: const RadialGradient(
              colors: [Color(0x00FFF0C7), Color(0x55FFD79D), Color(0x88FFBD67)],
              stops: [0.4, 0.74, 1],
            ),
          ),
        ),
        const Positioned(
          top: 2,
          child: Icon(Icons.air_rounded, size: 18, color: Color(0xFFFFF2D8)),
        ),
        const Positioned(
          top: 12,
          right: 8,
          child: Icon(
            Icons.keyboard_arrow_up_rounded,
            size: 18,
            color: Color(0xFFFFE7BA),
          ),
        ),
        const Positioned(
          top: 18,
          left: 7,
          child: Icon(
            Icons.keyboard_arrow_up_rounded,
            size: 16,
            color: Color(0xFFFFE0A2),
          ),
        ),
      ],
    );
  }
}

class _ExplosionBurst extends StatelessWidget {
  const _ExplosionBurst();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.35, end: 1),
        duration: const Duration(milliseconds: 420),
        builder: (context, value, child) {
          return Stack(
            alignment: Alignment.center,
            children: [
              Container(
                margin: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(
                    0x44FFB347,
                  ).withValues(alpha: 1 - (value * 0.45)),
                ),
              ),
              Transform.scale(
                scale: value,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      colors: [
                        Color(0xFFFFF1A8),
                        Color(0xFFFF9A3D),
                        Color(0x00FF5C00),
                      ],
                    ),
                  ),
                ),
              ),
              Transform.scale(
                scale: 0.55 + (value * 0.85),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  size: 20,
                  color: Color(0xFFFFF4C7),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HammerSmashOverlay extends StatelessWidget {
  const _HammerSmashOverlay({required this.effect, required this.overlayKey});

  final HammerSmashEffect effect;
  final Key overlayKey;

  @override
  Widget build(BuildContext context) {
    final (coreColor, edgeColor, icon) = switch (effect) {
      HammerSmashEffect.laser => (
        const Color(0xFFFFC66A),
        const Color(0xFFFF6B2C),
        Icons.flash_on_rounded,
      ),
      HammerSmashEffect.fan => (
        const Color(0xFFD9F5FF),
        const Color(0xFF62C9FF),
        Icons.air_rounded,
      ),
      HammerSmashEffect.mirror => (
        const Color(0xFFE9F6FF),
        const Color(0xFF8EB8FF),
        Icons.diamond_rounded,
      ),
    };

    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        key: overlayKey,
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 420),
        builder: (context, t, child) {
          final fadeOut = (1 - t).clamp(0.0, 1.0);
          final shardColor = edgeColor.withValues(alpha: 0.65 * fadeOut);
          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: 0.55 + (t * 0.85),
                child: Container(
                  margin: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        coreColor.withValues(alpha: 0.70 * fadeOut),
                        edgeColor.withValues(alpha: 0.28 * fadeOut),
                        const Color(0x00000000),
                      ],
                    ),
                  ),
                ),
              ),
              ..._hammerShardOffsets.map((offset) {
                final spread = 2 + (t * 16);
                return Transform.translate(
                  offset: Offset(offset.dx * spread, offset.dy * spread),
                  child: Transform.rotate(
                    angle: (t * 2.1) + (offset.dx * 0.6),
                    child: Container(
                      width: 8,
                      height: 3,
                      decoration: BoxDecoration(
                        color: shardColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                );
              }),
              Opacity(
                opacity: fadeOut,
                child: Transform.scale(
                  scale: 0.65 + (t * 0.75),
                  child: Icon(icon, size: 18, color: coreColor),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

const List<Offset> _hammerShardOffsets = <Offset>[
  Offset(-1.0, -0.6),
  Offset(-0.2, -1.0),
  Offset(0.8, -0.8),
  Offset(1.0, 0.1),
  Offset(0.6, 0.9),
  Offset(-0.5, 0.9),
  Offset(-1.0, 0.2),
];

BoxDecoration _tileDecoration(
  BoardTileType tileType, {
  required bool hasPickup,
  required bool isPreviewTile,
  required bool isValidPreviewTile,
}) {
  return BoxDecoration(
    color: _tileBackgroundColor(tileType, hasPickup: hasPickup),
    image: !hasPickup ? _boardTileDecorationImage(tileType) : null,
    borderRadius: BorderRadius.circular(8),
    border: Border.all(
      color: !isPreviewTile
          ? const Color(0x2A000000)
          : isValidPreviewTile
          ? const Color(0xFF356859)
          : const Color(0xFF8E5A2B),
      width: isPreviewTile ? 2 : 1,
    ),
  );
}

Color _tileBackgroundColor(BoardTileType tileType, {required bool hasPickup}) {
  if (hasPickup) {
    return switch (tileType) {
      BoardTileType.normal => const Color(0xFFCFECCF),
      BoardTileType.heatPlate => const Color(0xFFDCEEC8),
      BoardTileType.freezePlate => const Color(0xFFBFE5D0),
    };
  }

  return switch (tileType) {
    BoardTileType.normal => const Color(0xFFF8F2E8),
    BoardTileType.heatPlate => const Color(0xFFFBE2CC),
    BoardTileType.freezePlate => const Color(0xFF6CAFD4),
  };
}

DecorationImage? _boardTileDecorationImage(BoardTileType tileType) {
  return switch (tileType) {
    BoardTileType.heatPlate => const DecorationImage(
      image: AssetImage('assets/images/heat_plate.png'),
      fit: BoxFit.cover,
    ),
    BoardTileType.freezePlate => const DecorationImage(
      image: AssetImage('assets/images/freeze_plate.png'),
      fit: BoxFit.cover,
    ),
    BoardTileType.normal => null,
  };
}

class _DashedRoundedRectPainter extends CustomPainter {
  const _DashedRoundedRectPainter({
    required this.color,
    required this.strokeWidth,
    required this.dashLength,
    required this.gapLength,
    required this.radius,
    required this.inset,
  });

  final Color color;
  final double strokeWidth;
  final double dashLength;
  final double gapLength;
  final double radius;
  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      inset,
      inset,
      size.width - inset * 2,
      size.height - inset * 2,
    );
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final path = Path()..addRRect(rrect);
    final metrics = path.computeMetrics().toList();
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    for (final metric in metrics) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = min(distance + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRoundedRectPainter oldDelegate) {
    return color != oldDelegate.color ||
        strokeWidth != oldDelegate.strokeWidth ||
        dashLength != oldDelegate.dashLength ||
        gapLength != oldDelegate.gapLength ||
        radius != oldDelegate.radius ||
        inset != oldDelegate.inset;
  }
}

Map<BoardCoordinate, BeamTrace> _computeBeamTiles(
  Map<BoardCoordinate, BoardComponent> components,
  Map<BoardCoordinate, BeamDirection> beamDirections,
) {
  final beamTiles = <BoardCoordinate, BeamTrace>{};

  components.forEach((coordinate, component) {
    if (component != BoardComponent.laser) {
      return;
    }

    final direction = beamDirections[coordinate] ?? BeamDirection.down;
    _addLaserSide(
      beamTiles: beamTiles,
      coordinate: coordinate,
      side: direction,
    );

    _traceBeam(
      start: coordinate,
      direction: direction,
      components: components,
      beamTiles: beamTiles,
    );
  });

  return beamTiles;
}

void _traceBeam({
  required BoardCoordinate start,
  required BeamDirection direction,
  required Map<BoardCoordinate, BoardComponent> components,
  required Map<BoardCoordinate, BeamTrace> beamTiles,
}) {
  final visitedStates = <(BoardCoordinate, BeamDirection)>{};
  var currentDirection = direction;
  var current = _stepCoordinate(start, currentDirection);

  while (_isInsideBoardGlobal(current)) {
    final state = (current, currentDirection);
    if (!visitedStates.add(state)) {
      return;
    }

    final component = components[current];
    if (component == BoardComponent.wall) {
      return;
    }

    final incomingDirection = currentDirection;
    var outgoingDirection = currentDirection;

    if (component == BoardComponent.laser) {
      _addLaserSide(
        beamTiles: beamTiles,
        coordinate: current,
        side: _oppositeDirection(incomingDirection),
      );
      return;
    }

    if (component == BoardComponent.fan) {
      _addLaserSide(
        beamTiles: beamTiles,
        coordinate: current,
        side: _oppositeDirection(incomingDirection),
      );
      return;
    }

    if (component == BoardComponent.mirrorSlash) {
      outgoingDirection = _reflectOnSlashMirror(currentDirection);
    } else if (component == BoardComponent.mirrorBackslash) {
      outgoingDirection = _reflectOnBackslashMirror(currentDirection);
    }

    _addLaserSide(
      beamTiles: beamTiles,
      coordinate: current,
      side: _oppositeDirection(incomingDirection),
    );
    _addLaserSide(
      beamTiles: beamTiles,
      coordinate: current,
      side: outgoingDirection,
    );

    currentDirection = outgoingDirection;
    current = _stepCoordinate(current, currentDirection);
  }
}

void _addLaserSide({
  required Map<BoardCoordinate, BeamTrace> beamTiles,
  required BoardCoordinate coordinate,
  required BeamDirection side,
}) {
  final trace = beamTiles[coordinate];
  if (trace == null) {
    beamTiles[coordinate] = BeamTrace([side]);
    return;
  }
  trace.addSide(side);
}

BoardCoordinate _stepCoordinate(
  BoardCoordinate coordinate,
  BeamDirection direction,
) {
  final delta = switch (direction) {
    BeamDirection.up => const BoardCoordinate(0, -1),
    BeamDirection.right => const BoardCoordinate(1, 0),
    BeamDirection.down => const BoardCoordinate(0, 1),
    BeamDirection.left => const BoardCoordinate(-1, 0),
  };

  return BoardCoordinate(coordinate.x + delta.x, coordinate.y + delta.y);
}

bool _isInsideBoardGlobal(BoardCoordinate coordinate) {
  return coordinate.x >= 0 &&
      coordinate.x < boardColumns &&
      coordinate.y >= 0 &&
      coordinate.y < boardRows;
}

BeamDirection _reflectOnSlashMirror(BeamDirection direction) {
  return switch (direction) {
    BeamDirection.up => BeamDirection.right,
    BeamDirection.right => BeamDirection.up,
    BeamDirection.down => BeamDirection.left,
    BeamDirection.left => BeamDirection.down,
  };
}

BeamDirection _reflectOnBackslashMirror(BeamDirection direction) {
  return switch (direction) {
    BeamDirection.up => BeamDirection.left,
    BeamDirection.left => BeamDirection.up,
    BeamDirection.down => BeamDirection.right,
    BeamDirection.right => BeamDirection.down,
  };
}

class _ToolPanel extends StatelessWidget {
  const _ToolPanel({
    required this.roundNumber,
    required this.width,
    required this.height,
    required this.slotExtent,
    required this.toolSlots,
    required this.toolSlotBeamDirections,
    required this.selectedToolIndex,
    required this.compact,
    required this.vertical,
    required this.onSelectTool,
    required this.onReplay,
    required this.onMenu,
    required this.availableTools,
    required this.language,
  });

  final int roundNumber;
  final double width;
  final double height;
  final double slotExtent;
  final List<BoardComponent?> toolSlots;
  final Map<int, BeamDirection> toolSlotBeamDirections;
  final int selectedToolIndex;
  final bool compact;
  final bool vertical;
  final ValueChanged<int> onSelectTool;
  final VoidCallback onReplay;
  final VoidCallback onMenu;
  final Set<int> availableTools;
  final AppLanguage language;

  @override
  Widget build(BuildContext context) {
    final toolSlotWidgets = List<Widget>.generate(
      toolSlotsCount,
      (index) => _ToolSlot(
        toolSlots: toolSlots,
        toolSlotBeamDirections: toolSlotBeamDirections,
        index: index,
        slotExtent: slotExtent,
        isSelected: selectedToolIndex == index,
        isAvailable: availableTools.contains(index) || index == 0,
        language: language,
        onTap: () => onSelectTool(index),
      ),
    );

    final toolbar = vertical
        ? Wrap(spacing: 8, runSpacing: 8, children: toolSlotWidgets)
        : Wrap(spacing: 8, runSpacing: 8, children: toolSlotWidgets);

    final buttons = vertical
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                language == AppLanguage.zh
                    ? '\u7b2c $roundNumber \u5173'
                    : 'Round $roundNumber',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2F4F45),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: onReplay,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        minimumSize: const Size(0, 34),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: Text(
                        language == AppLanguage.zh ? '\u91cd\u73a9' : 'Replay',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: onMenu,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        minimumSize: const Size(0, 34),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: Text(
                        language == AppLanguage.zh ? '\u83dc\u5355' : 'Menu',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          )
        : Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                language == AppLanguage.zh
                    ? '\u7b2c $roundNumber \u5173'
                    : 'Round $roundNumber',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2F4F45),
                ),
              ),
              FilledButton(
                onPressed: onReplay,
                child: Text(
                  language == AppLanguage.zh ? '\u91cd\u73a9' : 'Replay',
                ),
              ),
              FilledButton.tonal(
                onPressed: onMenu,
                child: Text(
                  language == AppLanguage.zh ? '\u83dc\u5355' : 'Menu',
                ),
              ),
            ],
          );

    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBF3),
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(
              color: Color(0x12000000),
              blurRadius: 20,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: vertical
              ? Column(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: SizedBox(
                          width: (slotExtent * 2) + 8,
                          child: toolbar,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    buttons,
                  ],
                )
              : compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [toolbar, const SizedBox(height: 8), buttons],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: toolbar),
                    const SizedBox(width: 12),
                    buttons,
                  ],
                ),
        ),
      ),
    );
  }
}

class _ToolSlot extends StatelessWidget {
  const _ToolSlot({
    required this.toolSlots,
    required this.toolSlotBeamDirections,
    required this.index,
    required this.slotExtent,
    required this.isSelected,
    required this.isAvailable,
    required this.language,
    required this.onTap,
  });

  final List<BoardComponent?> toolSlots;
  final Map<int, BeamDirection> toolSlotBeamDirections;
  final int index;
  final double slotExtent;
  final bool isSelected;
  final bool isAvailable;
  final AppLanguage language;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isMoveMode = index == 0;
    final component = isAvailable ? toolSlots[index] : null;
    final label = isAvailable
        ? _toolLabelForComponent(component, index, language)
        : '';

    return Tooltip(
      message: label,
      waitDuration: const Duration(milliseconds: 250),
      child: InkWell(
        key: ValueKey('tool-slot-$index'),
        onTap: isAvailable ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: slotExtent,
          height: slotExtent,
          decoration: BoxDecoration(
            color: const Color(0xFFF2E9DA),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: const Color(0x1F000000),
              width: isSelected && isAvailable ? 1 : 2,
            ),
          ),
          child: Stack(
            children: [
              if (isSelected && isAvailable)
                const Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _DashedRoundedRectPainter(
                        color: Color(0xFF2F6B59),
                        strokeWidth: 2,
                        dashLength: 7,
                        gapLength: 4,
                        radius: 14,
                        inset: 2,
                      ),
                    ),
                  ),
                ),
              Center(
                child: !isAvailable
                    ? const SizedBox(width: 22, height: 22)
                    : component == null
                    ? Icon(
                        isMoveMode
                            ? Icons.open_with_rounded
                            : Icons.extension_rounded,
                        size: 24,
                        color: const Color(0xFF5A544B),
                      )
                    : _ToolIcon(
                        component: component,
                        isSelected: false,
                        beamDirection: toolSlotBeamDirections[index],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolIcon extends StatelessWidget {
  const _ToolIcon({
    required this.component,
    required this.isSelected,
    this.beamDirection,
  });

  final BoardComponent component;
  final bool isSelected;
  final BeamDirection? beamDirection;

  @override
  Widget build(BuildContext context) {
    final foregroundColor = isSelected ? Colors.white : const Color(0xFF5A544B);

    return _ComponentGlyph(
      component: component,
      beamDirection: beamDirection,
      color: foregroundColor,
      size: 28,
    );
  }
}

class _ComponentGlyph extends StatelessWidget {
  const _ComponentGlyph({
    required this.component,
    required this.color,
    required this.size,
    this.beamDirection,
  });

  final BoardComponent component;
  final BeamDirection? beamDirection;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fanAnimationFrames = component == BoardComponent.fan
        ? _fanAnimationFramesForDirection(beamDirection)
        : null;
    if (fanAnimationFrames != null && fanAnimationFrames.isNotEmpty) {
      return SizedBox(
        width: size + 8,
        height: size + 8,
        child: _AnimatedFanFrames(
          assetPaths: fanAnimationFrames,
          duration: _fanAnimationDuration,
          beamDirection: beamDirection ?? BeamDirection.down,
        ),
      );
    }

    final assetPath = _boardComponentAssetPath(
      component,
      beamDirection: beamDirection,
    );
    if (assetPath != null) {
      return SizedBox(
        width: component == BoardComponent.bomb ? size + 12 : size + 8,
        height: component == BoardComponent.bomb ? size + 12 : size + 8,
        child: Image.asset(assetPath, fit: BoxFit.contain),
      );
    }

    return switch (component) {
      BoardComponent.wall => Icon(Icons.stop_rounded, size: size, color: color),
      BoardComponent.laser => const SizedBox.shrink(),
      BoardComponent.fan => const SizedBox.shrink(),
      BoardComponent.mirrorSlash => const SizedBox.shrink(),
      BoardComponent.mirrorBackslash => const SizedBox.shrink(),
      BoardComponent.bomb => const SizedBox.shrink(),
      BoardComponent.torch => const SizedBox.shrink(),
      BoardComponent.bucket => const SizedBox.shrink(),
      BoardComponent.hammer => const SizedBox.shrink(),
      BoardComponent.wrenchClockwise => const SizedBox.shrink(),
      BoardComponent.wrenchCounterClockwise => const SizedBox.shrink(),
    };
  }
}

List<String>? _fanAnimationFramesForDirection(BeamDirection? beamDirection) {
  return switch (beamDirection ?? BeamDirection.down) {
    BeamDirection.up => _fanNorthAnimationFrames,
    BeamDirection.right => _fanEastAnimationFrames,
    BeamDirection.down => _fanSouthAnimationFrames,
    BeamDirection.left => _fanWestAnimationFrames,
  };
}

class _AnimatedAssetFrames extends StatefulWidget {
  const _AnimatedAssetFrames({
    required this.assetPaths,
    required this.duration,
  });

  final List<String> assetPaths;
  final Duration duration;

  @override
  State<_AnimatedAssetFrames> createState() => _AnimatedAssetFramesState();
}

class _AnimatedAssetFramesState extends State<_AnimatedAssetFrames>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..repeat();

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
        final frameCount = widget.assetPaths.length;
        final frameIndex = min(
          frameCount - 1,
          (_controller.value * frameCount).floor(),
        );
        return Image.asset(
          widget.assetPaths[frameIndex],
          fit: BoxFit.contain,
          gaplessPlayback: true,
        );
      },
    );
  }
}

class _AnimatedFanFrames extends StatefulWidget {
  const _AnimatedFanFrames({
    required this.assetPaths,
    required this.duration,
    required this.beamDirection,
  });

  final List<String> assetPaths;
  final Duration duration;
  final BeamDirection beamDirection;

  @override
  State<_AnimatedFanFrames> createState() => _AnimatedFanFramesState();
}

class _AnimatedFanFramesState extends State<_AnimatedFanFrames>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..repeat();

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
        final frameCount = widget.assetPaths.length;
        final frameIndex = min(
          frameCount - 1,
          (_controller.value * frameCount).floor(),
        );
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding:
                  widget.beamDirection == BeamDirection.up ||
                      widget.beamDirection == BeamDirection.down
                  ? const EdgeInsets.symmetric(vertical: 6)
                  : EdgeInsets.zero,
              child: Image.asset(
                widget.assetPaths[frameIndex],
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
            ),
            if (_fanWindOverlayRect(widget.beamDirection)
                case final overlayRect?)
              Positioned(
                left: overlayRect.left,
                top: overlayRect.top,
                width: overlayRect.width,
                height: overlayRect.height,
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _FanWindPainter(
                      progress: _controller.value,
                      direction: widget.beamDirection,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

Rect? _fanWindOverlayRect(BeamDirection direction) {
  return switch (direction) {
    BeamDirection.up => const Rect.fromLTWH(-8, -14, 80, 24),
    BeamDirection.down => const Rect.fromLTWH(-8, 44, 80, 24),
    BeamDirection.left => const Rect.fromLTWH(-16, 2, 28, 60),
    BeamDirection.right => const Rect.fromLTWH(44, 2, 28, 60),
  };
}

class _FanWindPainter extends CustomPainter {
  const _FanWindPainter({required this.progress, required this.direction});

  final double progress;
  final BeamDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    if (direction == BeamDirection.down) {
      _paintSouthWind(canvas, size);
      return;
    }
    if (direction == BeamDirection.up) {
      _paintNorthWind(canvas, size);
      return;
    }
    if (direction == BeamDirection.left) {
      _paintWestWind(canvas, size);
      return;
    }
    if (direction == BeamDirection.right) {
      _paintEastWind(canvas, size);
    }
  }

  void _paintSouthWind(Canvas canvas, Size size) {
    final opacity = 0.60 + (0.16 * (0.5 + 0.5 * sin(progress * pi * 2)));
    final paint = Paint()
      ..color = const Color(0xFF2D7FC2).withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(2.0, size.width * 0.028)
      ..strokeCap = StrokeCap.round;

    final centerXs = <double>[
      size.width * 0.40,
      size.width * 0.50,
      size.width * 0.60,
    ];
    final lineHeight = size.height * 0.72;
    final waveAmplitude = size.width * 0.045;
    final phaseBase = progress * pi * 2;

    for (var i = 0; i < centerXs.length; i++) {
      final baseX = centerXs[i];
      final phase = phaseBase + (i * 0.7);
      final topY = size.height * 0.08;
      final bottomY = topY + lineHeight;
      final controlY1 = size.height * 0.30;
      final controlY2 = size.height * 0.56;
      final shift1 = sin(phase) * waveAmplitude;
      final shift2 = sin(phase + 1.2) * waveAmplitude;
      final shift3 = sin(phase + 2.1) * waveAmplitude;
      final path = Path()
        ..moveTo(baseX, topY)
        ..cubicTo(
          baseX + shift1,
          controlY1,
          baseX + shift2,
          controlY2,
          baseX + shift3,
          bottomY,
        );
      canvas.drawPath(path, paint);
    }
  }

  void _paintNorthWind(Canvas canvas, Size size) {
    final opacity = 0.60 + (0.16 * (0.5 + 0.5 * sin(progress * pi * 2)));
    final paint = Paint()
      ..color = const Color(0xFF2D7FC2).withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(2.0, size.width * 0.028)
      ..strokeCap = StrokeCap.round;

    final centerXs = <double>[
      size.width * 0.40,
      size.width * 0.50,
      size.width * 0.60,
    ];
    final lineHeight = size.height * 0.72;
    final waveAmplitude = size.width * 0.045;
    final phaseBase = progress * pi * 2;

    for (var i = 0; i < centerXs.length; i++) {
      final baseX = centerXs[i];
      final phase = phaseBase + (i * 0.7);
      final bottomY = size.height * 0.92;
      final topY = bottomY - lineHeight;
      final controlY1 = size.height * 0.70;
      final controlY2 = size.height * 0.44;
      final shift1 = sin(phase) * waveAmplitude;
      final shift2 = sin(phase + 1.2) * waveAmplitude;
      final shift3 = sin(phase + 2.1) * waveAmplitude;
      final path = Path()
        ..moveTo(baseX, bottomY)
        ..cubicTo(
          baseX + shift1,
          controlY1,
          baseX + shift2,
          controlY2,
          baseX + shift3,
          topY,
        );
      canvas.drawPath(path, paint);
    }
  }

  void _paintWestWind(Canvas canvas, Size size) {
    final opacity = 0.60 + (0.16 * (0.5 + 0.5 * sin(progress * pi * 2)));
    final paint = Paint()
      ..color = const Color(0xFF2D7FC2).withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(2.0, size.height * 0.028)
      ..strokeCap = StrokeCap.round;

    final centerYs = <double>[
      size.height * 0.40,
      size.height * 0.50,
      size.height * 0.60,
    ];
    final lineWidth = size.width * 0.72;
    final waveAmplitude = size.height * 0.045;
    final phaseBase = progress * pi * 2;

    for (var i = 0; i < centerYs.length; i++) {
      final baseY = centerYs[i];
      final phase = phaseBase + (i * 0.7);
      final rightX = size.width * 0.92;
      final leftX = rightX - lineWidth;
      final controlX1 = size.width * 0.70;
      final controlX2 = size.width * 0.44;
      final shift1 = sin(phase) * waveAmplitude;
      final shift2 = sin(phase + 1.2) * waveAmplitude;
      final shift3 = sin(phase + 2.1) * waveAmplitude;
      final path = Path()
        ..moveTo(rightX, baseY)
        ..cubicTo(
          controlX1,
          baseY + shift1,
          controlX2,
          baseY + shift2,
          leftX,
          baseY + shift3,
        );
      canvas.drawPath(path, paint);
    }
  }

  void _paintEastWind(Canvas canvas, Size size) {
    final opacity = 0.60 + (0.16 * (0.5 + 0.5 * sin(progress * pi * 2)));
    final paint = Paint()
      ..color = const Color(0xFF2D7FC2).withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(2.0, size.height * 0.028)
      ..strokeCap = StrokeCap.round;

    final centerYs = <double>[
      size.height * 0.40,
      size.height * 0.50,
      size.height * 0.60,
    ];
    final lineWidth = size.width * 0.72;
    final waveAmplitude = size.height * 0.045;
    final phaseBase = progress * pi * 2;

    for (var i = 0; i < centerYs.length; i++) {
      final baseY = centerYs[i];
      final phase = phaseBase + (i * 0.7);
      final leftX = size.width * 0.08;
      final rightX = leftX + lineWidth;
      final controlX1 = size.width * 0.30;
      final controlX2 = size.width * 0.56;
      final shift1 = sin(phase) * waveAmplitude;
      final shift2 = sin(phase + 1.2) * waveAmplitude;
      final shift3 = sin(phase + 2.1) * waveAmplitude;
      final path = Path()
        ..moveTo(leftX, baseY)
        ..cubicTo(
          controlX1,
          baseY + shift1,
          controlX2,
          baseY + shift2,
          rightX,
          baseY + shift3,
        );
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _FanWindPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.direction != direction;
  }
}

String? _boardComponentAssetPath(
  BoardComponent component, {
  BeamDirection? beamDirection,
}) {
  return switch (component) {
    BoardComponent.wall => 'assets/images/wall.png',
    BoardComponent.fan => switch (beamDirection ?? BeamDirection.down) {
      BeamDirection.up => 'assets/images/fan_north.png',
      BeamDirection.right => 'assets/images/fan_east.png',
      BeamDirection.down => 'assets/images/fan_south.png',
      BeamDirection.left => 'assets/images/fan_west.png',
    },
    BoardComponent.mirrorSlash => 'assets/images/mirror_slash.png',
    BoardComponent.mirrorBackslash => 'assets/images/mirror_backslash.png',
    BoardComponent.bomb => 'assets/images/bomb.png',
    BoardComponent.torch => 'assets/images/torch.png',
    BoardComponent.bucket => 'assets/images/bucket.png',
    BoardComponent.hammer => 'assets/images/hammer.png',
    BoardComponent.wrenchClockwise => 'assets/images/wrench_clockwise.png',
    BoardComponent.wrenchCounterClockwise =>
      'assets/images/wrench_counterclockwise.png',
    BoardComponent.laser => switch (beamDirection ?? BeamDirection.down) {
      BeamDirection.up => 'assets/images/laser_north.png',
      BeamDirection.right => 'assets/images/laser_east.png',
      BeamDirection.down => 'assets/images/laser_south.png',
      BeamDirection.left => 'assets/images/laser_west.png',
    },
  };
}

Set<int> _buildAvailableTools(List<BoardComponent?> toolSlots) {
  final availableTools = <int>{0};
  for (var index = 1; index < toolSlots.length; index++) {
    if (toolSlots[index] != null) {
      availableTools.add(index);
    }
  }

  return availableTools;
}

bool _isPlaceableToolComponent(BoardComponent? component) {
  return switch (component) {
    BoardComponent.laser => true,
    BoardComponent.fan => true,
    BoardComponent.mirrorSlash => true,
    BoardComponent.mirrorBackslash => true,
    BoardComponent.bomb => true,
    _ => false,
  };
}

bool _canUseToolOnCoordinate({
  required BoardComponent? tool,
  required BoardCoordinate coordinate,
  required BoardCoordinate playerCoordinate,
  required SpriteState spriteState,
  required Set<BoardCoordinate> armedBombs,
  required Map<BoardCoordinate, BoardComponent> boardComponents,
  required Map<BoardCoordinate, BoardTileType> tileTypes,
  required Map<BoardCoordinate, BoardComponent> pickupComponents,
  required Map<BoardCoordinate, BoardComponent> placedComponents,
}) {
  if (tool == null) {
    return false;
  }

  if (_isPlaceableToolComponent(tool)) {
    return !boardComponents.containsKey(coordinate) &&
        (tileTypes[coordinate] ?? BoardTileType.normal) ==
            BoardTileType.normal &&
        !pickupComponents.containsKey(coordinate) &&
        !placedComponents.containsKey(coordinate) &&
        coordinate != playerCoordinate;
  }

  if (tool == BoardComponent.torch) {
    return (coordinate == playerCoordinate &&
            spriteState == SpriteState.frozen) ||
        (placedComponents[coordinate] ?? boardComponents[coordinate]) ==
            BoardComponent.bomb;
  }
  if (tool == BoardComponent.bucket) {
    return (coordinate == playerCoordinate &&
            (spriteState == SpriteState.normal ||
                spriteState == SpriteState.floating)) ||
        ((placedComponents[coordinate] ?? boardComponents[coordinate]) ==
                BoardComponent.bomb &&
            armedBombs.contains(coordinate));
  }
  if (tool == BoardComponent.hammer) {
    final component =
        placedComponents[coordinate] ?? boardComponents[coordinate];
    return (coordinate == playerCoordinate &&
            (spriteState == SpriteState.frozen ||
                spriteState == SpriteState.floating)) ||
        component == BoardComponent.bomb ||
        _isHammerSmashableComponent(component);
  }
  if (tool == BoardComponent.wrenchClockwise ||
      tool == BoardComponent.wrenchCounterClockwise) {
    final component =
        placedComponents[coordinate] ?? boardComponents[coordinate];
    return _isRotatableToolComponent(component);
  }

  return false;
}

bool _isHammerSmashableComponent(BoardComponent? component) {
  return switch (component) {
    BoardComponent.laser => true,
    BoardComponent.fan => true,
    BoardComponent.mirrorSlash => true,
    BoardComponent.mirrorBackslash => true,
    _ => false,
  };
}

bool _isRotatableToolComponent(BoardComponent? component) {
  return switch (component) {
    BoardComponent.laser => true,
    BoardComponent.fan => true,
    BoardComponent.mirrorSlash => true,
    BoardComponent.mirrorBackslash => true,
    _ => false,
  };
}

BoardComponent _rotateToolComponent(
  BoardComponent component, {
  required bool clockwise,
}) {
  return switch (component) {
    BoardComponent.mirrorSlash => BoardComponent.mirrorBackslash,
    BoardComponent.mirrorBackslash => BoardComponent.mirrorSlash,
    _ => component,
  };
}

BeamDirection _rotateToolBeamDirection(
  BeamDirection direction, {
  required bool clockwise,
}) {
  if (clockwise) {
    return switch (direction) {
      BeamDirection.up => BeamDirection.right,
      BeamDirection.right => BeamDirection.down,
      BeamDirection.down => BeamDirection.left,
      BeamDirection.left => BeamDirection.up,
    };
  }

  return switch (direction) {
    BeamDirection.up => BeamDirection.left,
    BeamDirection.left => BeamDirection.down,
    BeamDirection.down => BeamDirection.right,
    BeamDirection.right => BeamDirection.up,
  };
}

String _toolLabelForComponentV2(
  BoardComponent? component,
  int index,
  AppLanguage language,
) {
  final isZh = language == AppLanguage.zh;
  if (index == 0) {
    return isZh ? '\u79fb\u52a8' : 'Move';
  }

  return switch (component) {
    BoardComponent.wall => isZh ? '\u5899' : 'Wall',
    BoardComponent.laser => isZh ? '\u6fc0\u5149' : 'Laser',
    BoardComponent.fan => isZh ? '\u98ce\u6247' : 'Fan',
    BoardComponent.mirrorSlash => isZh ? '\u955c\u5b50 /' : 'Mirror /',
    BoardComponent.mirrorBackslash => isZh ? '\u955c\u5b50 \\' : 'Mirror \\',
    BoardComponent.bomb => isZh ? '\u70b8\u5f39' : 'Bomb',
    BoardComponent.torch => isZh ? '\u706b\u628a' : 'Torch',
    BoardComponent.bucket => isZh ? '\u6c34\u6876' : 'Bucket',
    BoardComponent.hammer => isZh ? '\u9524\u5b50' : 'Hammer',
    BoardComponent.wrenchClockwise =>
      isZh ? '\u6273\u624b \u2192' : 'Wrench CW',
    BoardComponent.wrenchCounterClockwise =>
      isZh ? '\u6273\u624b \u2190' : 'Wrench CCW',
    null => '',
  };
}

String _toolLabelForComponent(
  BoardComponent? component,
  int index,
  AppLanguage language,
) {
  return _toolLabelForComponentV2(component, index, language);
}
