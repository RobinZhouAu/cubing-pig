import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';

import 'round_editor_storage.dart';

const int editorBoardRows = 10;
const int editorBoardColumns = 16;
const int editorToolSlots = 10;
const int editorFirstPlaceableToolSlot = 1;

enum EditorPaletteItem {
  erase,
  wall,
  heatPlateTile,
  freezePlateTile,
  laser,
  fan,
  mirror,
  bomb,
  torch,
  bucket,
  hammer,
  wrench,
  spriteStart,
  target,
}

enum EditorTileType { heatPlate, freezePlate }

class RoundEditorPage extends StatefulWidget {
  const RoundEditorPage({super.key});

  @override
  State<RoundEditorPage> createState() => _RoundEditorPageState();
}

class _RoundEditorPageState extends State<RoundEditorPage> {
  final TextEditingController _roundNumberController = TextEditingController(
    text: '2',
  );
  final TextEditingController _titleZhController = TextEditingController();
  final TextEditingController _titleEnController = TextEditingController();
  final TextEditingController _hintZhController = TextEditingController();
  final TextEditingController _hintEnController = TextEditingController();

  final Set<_Cell> _walls = <_Cell>{};
  final Map<_Cell, EditorTileType> _tileTypes = <_Cell, EditorTileType>{};
  final Map<_Cell, _BoardTool> _boardTools = <_Cell, _BoardTool>{};
  final Map<_Cell, _BoardTool> _pickupTools = <_Cell, _BoardTool>{};
  final List<_BoardTool?> _toolPanel = List<_BoardTool?>.filled(
    editorToolSlots,
    null,
  );

  _Cell _spriteStart = const _Cell(0, 0);
  _Cell _target = const _Cell(15, 9);
  EditorPaletteItem _selectedPaletteItem = EditorPaletteItem.wall;
  bool _placeAsPickup = false;
  String _status = '';

  @override
  void initState() {
    super.initState();
    _newRound();
  }

  @override
  void dispose() {
    _roundNumberController.dispose();
    _titleZhController.dispose();
    _titleEnController.dispose();
    _hintZhController.dispose();
    _hintEnController.dispose();
    super.dispose();
  }

  Future<void> _loadRound(int roundNumber) async {
    final rawJson = await loadRoundJson(roundNumber);
    if (rawJson == null) {
      setState(() {
        _status = 'File not found for round_$roundNumber.json';
      });
      return;
    }

    _applyRoundJson(
      rawJson,
      roundNumber: roundNumber,
      status: 'Loaded round_$roundNumber.json',
    );
  }

  Future<void> _loadRoundFromFile() async {
    try {
      final rawJson = await pickRoundJsonFile();
      if (rawJson == null) {
        setState(() {
          _status = 'No JSON file selected.';
        });
        return;
      }
      _applyRoundJson(rawJson, status: 'Loaded selected JSON file');
    } catch (error) {
      setState(() {
        _status = 'Load file failed: $error';
      });
    }
  }

  void _applyRoundJson(
    String rawJson, {
    int? roundNumber,
    required String status,
  }) {
    final jsonMap = jsonDecode(rawJson) as Map<String, dynamic>;
    final walls = ((jsonMap['walls'] as List<dynamic>? ?? <dynamic>[]))
        .map((item) => _Cell.fromJson(item as Map<String, dynamic>))
        .toSet();
    final boardTools = <_Cell, _BoardTool>{};
    for (final item
        in (jsonMap['boardTools'] as List<dynamic>? ?? <dynamic>[])) {
      final toolJson = item as Map<String, dynamic>;
      final cell = _Cell.fromJson(toolJson['position'] as Map<String, dynamic>);
      boardTools[cell] = _BoardTool.fromJson(toolJson);
    }

    final pickupTools = <_Cell, _BoardTool>{};
    for (final item
        in (jsonMap['pickupTools'] as List<dynamic>? ?? <dynamic>[])) {
      final toolJson = item as Map<String, dynamic>;
      final cell = _Cell.fromJson(toolJson['position'] as Map<String, dynamic>);
      pickupTools[cell] = _BoardTool.fromJson(toolJson);
    }

    final toolPanel = List<_BoardTool?>.filled(editorToolSlots, null);
    for (final item
        in (jsonMap['toolPanel'] as List<dynamic>? ?? <dynamic>[])) {
      final toolJson = item as Map<String, dynamic>;
      final slot = toolJson['slot'] as int;
      if (slot >= editorFirstPlaceableToolSlot && slot < editorToolSlots) {
        toolPanel[slot] = _BoardTool.fromJson(toolJson);
      }
    }

    final tileTypes = <_Cell, EditorTileType>{};
    for (final item in (jsonMap['tiles'] as List<dynamic>? ?? <dynamic>[])) {
      final tileJson = item as Map<String, dynamic>;
      final cell = _Cell.fromJson(tileJson['position'] as Map<String, dynamic>);
      final tileType = _editorTileTypeFromString(tileJson['type'] as String?);
      if (tileType != null) {
        tileTypes[cell] = tileType;
      }
    }

    setState(() {
      _walls
        ..clear()
        ..addAll(walls);
      _tileTypes
        ..clear()
        ..addAll(tileTypes);
      _boardTools
        ..clear()
        ..addAll(boardTools);
      _pickupTools
        ..clear()
        ..addAll(pickupTools);
      for (var i = 0; i < editorToolSlots; i++) {
        _toolPanel[i] = toolPanel[i];
      }
      _toolPanel[0] = null;
      _spriteStart = _Cell.fromJson(
        jsonMap['spriteStart'] as Map<String, dynamic>? ??
            const <String, dynamic>{'x': 0, 'y': 0},
      );
      _target = _Cell.fromJson(
        jsonMap['target'] as Map<String, dynamic>? ??
            const <String, dynamic>{'x': 15, 'y': 9},
      );
      _titleZhController.text =
          ((jsonMap['title'] as Map<String, dynamic>?)?['zh'] as String?) ?? '';
      _titleEnController.text =
          ((jsonMap['title'] as Map<String, dynamic>?)?['en'] as String?) ?? '';
      _hintZhController.text =
          ((jsonMap['hint'] as Map<String, dynamic>?)?['zh'] as String?) ?? '';
      _hintEnController.text =
          ((jsonMap['hint'] as Map<String, dynamic>?)?['en'] as String?) ?? '';
      if (roundNumber != null) {
        _roundNumberController.text = '$roundNumber';
      }
      _status = status;
    });
  }

  void _newRound() {
    setState(() {
      _walls
        ..clear()
        ..clear();
      _tileTypes.clear();
      _boardTools.clear();
      _pickupTools.clear();
      for (var i = 0; i < editorToolSlots; i++) {
        _toolPanel[i] = null;
      }
      _spriteStart = const _Cell(0, 0);
      _target = const _Cell(15, 9);
      _roundNumberController.text = '0';
      _titleZhController.clear();
      _titleEnController.clear();
      _hintZhController.clear();
      _hintEnController.clear();
      _selectedPaletteItem = EditorPaletteItem.wall;
      _placeAsPickup = false;
      _status = '';
    });
  }

  void _addBoundaryWalls() {
    setState(() {
      _spriteStart = const _Cell(1, 1);
      _target = const _Cell(14, 8);

      for (var y = 0; y < editorBoardRows; y++) {
        for (var x = 0; x < editorBoardColumns; x++) {
          final isBoundary =
              x == 0 ||
              y == 0 ||
              x == editorBoardColumns - 1 ||
              y == editorBoardRows - 1;
          if (!isBoundary) {
            continue;
          }

          final cell = _Cell(x, y);
          _boardTools.remove(cell);
          _pickupTools.remove(cell);
          _walls.add(cell);
        }
      }

      _status =
          'Added boundary walls and moved sprite/target to (1,1) and (14,8).';
    });
  }

  Future<void> _saveRound() async {
    final roundNumber = int.tryParse(_roundNumberController.text.trim());
    if (roundNumber == null) {
      setState(() {
        _status = 'Invalid round number.';
      });
      return;
    }

    final jsonMap = <String, dynamic>{
      'walls': _sortedCells(_walls).map((cell) => cell.toJson()).toList(),
      'tiles': _sortedTileTypes().map((entry) {
        return <String, dynamic>{
          'position': entry.key.toJson(),
          'type': _editorTileTypeToString(entry.value),
        };
      }).toList(),
      'boardTools': _sortedBoardTools().map((entry) {
        return entry.value.toJson(position: entry.key);
      }).toList(),
      'pickupTools': _sortedPickupTools().map((entry) {
        return entry.value.toJson(position: entry.key);
      }).toList(),
      'toolPanel': <Map<String, dynamic>>[
        for (var index = 0; index < _toolPanel.length; index++)
          if (index >= editorFirstPlaceableToolSlot &&
              _toolPanel[index] != null)
            _toolPanel[index]!.toPanelJson(slot: index),
      ],
      'spriteStart': _spriteStart.toJson(),
      'target': _target.toJson(),
      'title': {'zh': _titleZhController.text, 'en': _titleEnController.text},
      'hint': {'zh': _hintZhController.text, 'en': _hintEnController.text},
    };

    final encoder = const JsonEncoder.withIndent('  ');
    final payload = '${encoder.convert(jsonMap)}\n';
    try {
      final location = await saveRoundJson(roundNumber, payload);
      setState(() {
        _status = 'Saved $location';
      });
    } catch (error) {
      setState(() {
        _status = 'Save failed: $error';
      });
    }
  }

  void _applyBoardEdit(_Cell cell) {
    setState(() {
      switch (_selectedPaletteItem) {
        case EditorPaletteItem.erase:
          _removeBoardContent(cell);
        case EditorPaletteItem.wall:
          if (!_relocateSpecialMarkersFrom(cell)) {
            return;
          }
          _boardTools.remove(cell);
          _pickupTools.remove(cell);
          _walls.add(cell);
        case EditorPaletteItem.heatPlateTile:
          _tileTypes[cell] = EditorTileType.heatPlate;
        case EditorPaletteItem.freezePlateTile:
          _tileTypes[cell] = EditorTileType.freezePlate;
        case EditorPaletteItem.spriteStart:
          _walls.remove(cell);
          _boardTools.remove(cell);
          _spriteStart = cell;
        case EditorPaletteItem.target:
          _target = cell;
        default:
          final tool = _toolFromPalette(_selectedPaletteItem);
          if (tool != null) {
            if (!_relocateSpecialMarkersFrom(cell)) {
              return;
            }
            final placeAsPickup =
                _placeAsPickup ||
                _isPickupOnlyPaletteItem(_selectedPaletteItem);
            _walls.remove(cell);
            if (placeAsPickup) {
              _boardTools.remove(cell);
              _pickupTools[cell] = tool;
            } else {
              _pickupTools.remove(cell);
              _boardTools[cell] = tool;
            }
          }
      }
    });
  }

  bool _relocateSpecialMarkersFrom(_Cell occupiedCell) {
    final movedMarkers = <String>[];
    _Cell? nextSpriteStart;
    _Cell? nextTarget;

    if (_spriteStart == occupiedCell) {
      nextSpriteStart = _findNearbyEmptyCell(
        center: occupiedCell,
        reservedCells: <_Cell>{},
        markerToIgnore: _spriteStart,
      );
      if (nextSpriteStart == null) {
        _status = 'No nearby empty tile for sprite.';
        return false;
      }
      movedMarkers.add('sprite');
    }

    if (_target == occupiedCell) {
      nextTarget = _findNearbyEmptyCell(
        center: occupiedCell,
        reservedCells: {?nextSpriteStart},
        markerToIgnore: _target,
      );
      if (nextTarget == null) {
        _status = 'No nearby empty tile for target.';
        return false;
      }
      movedMarkers.add('target');
    }

    if (nextSpriteStart != null) {
      _spriteStart = nextSpriteStart;
    }
    if (nextTarget != null) {
      _target = nextTarget;
    }

    if (movedMarkers.isNotEmpty) {
      _status = 'Moved ${movedMarkers.join(' and ')} to a nearby empty tile.';
    }
    return true;
  }

  _Cell? _findNearbyEmptyCell({
    required _Cell center,
    required Set<_Cell> reservedCells,
    required _Cell markerToIgnore,
  }) {
    for (final candidate in _adjacentCells(center)) {
      if (_isEmptyForSpecialMarker(
        candidate,
        reservedCells: reservedCells,
        markerToIgnore: markerToIgnore,
      )) {
        return candidate;
      }
    }
    return null;
  }

  bool _isEmptyForSpecialMarker(
    _Cell cell, {
    required Set<_Cell> reservedCells,
    required _Cell markerToIgnore,
  }) {
    if (reservedCells.contains(cell)) {
      return false;
    }
    if (_walls.contains(cell) ||
        _boardTools.containsKey(cell) ||
        _pickupTools.containsKey(cell)) {
      return false;
    }
    if (_spriteStart == cell && _spriteStart != markerToIgnore) {
      return false;
    }
    if (_target == cell && _target != markerToIgnore) {
      return false;
    }
    return true;
  }

  Iterable<_Cell> _adjacentCells(_Cell center) sync* {
    const offsets = <(int, int)>[
      (0, -1),
      (1, 0),
      (0, 1),
      (-1, 0),
      (1, -1),
      (1, 1),
      (-1, 1),
      (-1, -1),
    ];

    for (final (dx, dy) in offsets) {
      final candidate = _Cell(center.x + dx, center.y + dy);
      if (_isInsideEditorBoard(candidate)) {
        yield candidate;
      }
    }
  }

  bool _isInsideEditorBoard(_Cell cell) {
    return cell.x >= 0 &&
        cell.x < editorBoardColumns &&
        cell.y >= 0 &&
        cell.y < editorBoardRows;
  }

  void _removeBoardContent(_Cell cell) {
    _walls.remove(cell);
    _tileTypes.remove(cell);
    _boardTools.remove(cell);
    _pickupTools.remove(cell);
    if (_spriteStart == cell) {
      _spriteStart = const _Cell(0, 0);
    }
    if (_target == cell) {
      _target = const _Cell(15, 9);
    }
  }

  void _cycleBoardToolDirection(_Cell cell) {
    final tool = _boardTools[cell] ?? _pickupTools[cell];
    if (tool == null || !tool.canCycleDirection) {
      return;
    }
    setState(() {
      if (_boardTools.containsKey(cell)) {
        _boardTools[cell] = tool.cycled();
      } else {
        _pickupTools[cell] = tool.cycled();
      }
    });
  }

  void _applyToolPanelEdit(int index) {
    if (index < editorFirstPlaceableToolSlot) {
      return;
    }
    setState(() {
      if (_selectedPaletteItem == EditorPaletteItem.erase) {
        _toolPanel[index] = null;
        return;
      }
      final tool = _toolFromPalette(_selectedPaletteItem);
      if (tool == null) {
        return;
      }
      _toolPanel[index] = tool;
    });
  }

  void _cycleToolPanelDirection(int index) {
    if (index < editorFirstPlaceableToolSlot) {
      return;
    }
    final tool = _toolPanel[index];
    if (tool == null || !tool.canCycleDirection) {
      return;
    }
    setState(() {
      _toolPanel[index] = tool.cycled();
    });
  }

  _BoardTool? _toolFromPalette(EditorPaletteItem item) {
    return switch (item) {
      EditorPaletteItem.laser => const _BoardTool.laser('north'),
      EditorPaletteItem.fan => const _BoardTool.fan('north'),
      EditorPaletteItem.mirror => const _BoardTool.mirror('/'),
      EditorPaletteItem.bomb => const _BoardTool.simple('bomb'),
      EditorPaletteItem.torch => const _BoardTool.simple('torch'),
      EditorPaletteItem.bucket => const _BoardTool.simple('bucket'),
      EditorPaletteItem.hammer => const _BoardTool.simple('hammer'),
      EditorPaletteItem.wrench => const _BoardTool.wrench('clockwise'),
      _ => null,
    };
  }

  bool _isPickupOnlyPaletteItem(EditorPaletteItem item) {
    return switch (item) {
      EditorPaletteItem.torch ||
      EditorPaletteItem.bucket ||
      EditorPaletteItem.hammer ||
      EditorPaletteItem.wrench => true,
      _ => false,
    };
  }

  List<_Cell> _sortedCells(Set<_Cell> cells) {
    final list = cells.toList();
    list.sort((a, b) => a.y == b.y ? a.x.compareTo(b.x) : a.y.compareTo(b.y));
    return list;
  }

  List<MapEntry<_Cell, _BoardTool>> _sortedBoardTools() {
    final list = _boardTools.entries.toList();
    list.sort((a, b) {
      if (a.key.y != b.key.y) {
        return a.key.y.compareTo(b.key.y);
      }
      return a.key.x.compareTo(b.key.x);
    });
    return list;
  }

  List<MapEntry<_Cell, _BoardTool>> _sortedPickupTools() {
    final list = _pickupTools.entries.toList();
    list.sort((a, b) {
      if (a.key.y != b.key.y) {
        return a.key.y.compareTo(b.key.y);
      }
      return a.key.x.compareTo(b.key.x);
    });
    return list;
  }

  List<MapEntry<_Cell, EditorTileType>> _sortedTileTypes() {
    final list = _tileTypes.entries.toList();
    list.sort((a, b) {
      if (a.key.y != b.key.y) {
        return a.key.y.compareTo(b.key.y);
      }
      return a.key.x.compareTo(b.key.x);
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    const leftPaneWidth = 360.0;
    const boardSpacing = 4.0;
    const toolPanelSpacing = 8.0;
    const toolPanelColumns = 10;
    const toolPanelRows = 1;
    const rightHeaderHeight = 12.0;
    const toolPanelHeaderHeight = 28.0;

    return Scaffold(
      appBar: AppBar(title: const Text('Round Editor')),
      body: Row(
        children: [
          SizedBox(
            width: leftPaneWidth,
            child: DecoratedBox(
              decoration: const BoxDecoration(color: Color(0xFFF6F1E7)),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return ScrollConfiguration(
                    behavior: ScrollConfiguration.of(
                      context,
                    ).copyWith(scrollbars: false),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                SizedBox(
                                  width: 112,
                                  child: TextField(
                                    controller: _roundNumberController,
                                    decoration: const InputDecoration(
                                      labelText: 'Round',
                                    ),
                                    keyboardType: TextInputType.number,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton(
                                  onPressed: () {
                                    final roundNumber = int.tryParse(
                                      _roundNumberController.text.trim(),
                                    );
                                    if (roundNumber != null) {
                                      _loadRound(roundNumber);
                                    }
                                  },
                                  child: const Text('Open'),
                                ),
                                const SizedBox(width: 8),
                                FilledButton.tonal(
                                  onPressed: _saveRound,
                                  child: const Text('Save'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                FilledButton.tonal(
                                  onPressed: _loadRoundFromFile,
                                  child: const Text('Load'),
                                ),
                                OutlinedButton(
                                  onPressed: _newRound,
                                  child: const Text('New'),
                                ),
                                OutlinedButton(
                                  onPressed: _addBoundaryWalls,
                                  child: const Text('Boarder Wall'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              controller: _titleZhController,
                              decoration: const InputDecoration(
                                labelText: 'Title ZH',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _titleEnController,
                              decoration: const InputDecoration(
                                labelText: 'Title EN',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _hintZhController,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Hint ZH',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _hintEnController,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Hint EN',
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Palette',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final item in EditorPaletteItem.values)
                                  _PaletteChip(
                                    item: item,
                                    selected: _selectedPaletteItem == item,
                                    onTap: () {
                                      setState(() {
                                        _selectedPaletteItem = item;
                                      });
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              value: _placeAsPickup,
                              title: const Text('Place As Pickup'),
                              subtitle: const Text(
                                'Picked up by walking onto the tile',
                              ),
                              onChanged: (value) {
                                setState(() {
                                  _placeAsPickup = value;
                                });
                              },
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _status,
                              style: const TextStyle(
                                color: Color(0xFF355B4B),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final widthBound =
                      (constraints.maxWidth -
                          ((editorBoardColumns - 1) * boardSpacing)) /
                      editorBoardColumns;
                  final heightBound =
                      (constraints.maxHeight -
                          rightHeaderHeight -
                          toolPanelHeaderHeight -
                          ((editorBoardRows - 1) * boardSpacing) -
                          toolPanelSpacing -
                          ((toolPanelRows - 1) * toolPanelSpacing)) /
                      (editorBoardRows + toolPanelRows);
                  final tileExtent = max(24.0, min(widthBound, heightBound));
                  final boardWidth =
                      tileExtent * editorBoardColumns +
                      ((editorBoardColumns - 1) * boardSpacing);
                  final boardHeight =
                      tileExtent * editorBoardRows +
                      ((editorBoardRows - 1) * boardSpacing);
                  final toolPanelWidth =
                      tileExtent * toolPanelColumns +
                      ((toolPanelColumns - 1) * toolPanelSpacing);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 12),
                      Expanded(
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: boardWidth,
                                height: boardHeight,
                                child: GridView.builder(
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount:
                                      editorBoardRows * editorBoardColumns,
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: editorBoardColumns,
                                        crossAxisSpacing: boardSpacing,
                                        mainAxisSpacing: boardSpacing,
                                      ),
                                  itemBuilder: (context, index) {
                                    final y = index ~/ editorBoardColumns;
                                    final x = index % editorBoardColumns;
                                    final cell = _Cell(x, y);
                                    final wall = _walls.contains(cell);
                                    final tileType = _tileTypes[cell];
                                    final tool = _boardTools[cell];
                                    final pickupTool = _pickupTools[cell];
                                    final isSprite = _spriteStart == cell;
                                    final isTarget = _target == cell;
                                    return _BoardCellTile(
                                      cell: cell,
                                      wall: wall,
                                      tileType: tileType,
                                      tool: tool,
                                      pickupTool: pickupTool,
                                      isSprite: isSprite,
                                      isTarget: isTarget,
                                      onTap: () => _applyBoardEdit(cell),
                                      onDeleteTool:
                                          (wall ||
                                              tileType != null ||
                                              tool != null ||
                                              pickupTool != null)
                                          ? () {
                                              setState(() {
                                                _removeBoardContent(cell);
                                              });
                                            }
                                          : null,
                                      onRotateTool:
                                          ((tool ?? pickupTool)
                                                  ?.canCycleDirection ??
                                              false)
                                          ? () => _cycleBoardToolDirection(cell)
                                          : null,
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: toolPanelSpacing),
                              SizedBox(
                                width: toolPanelWidth,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      'Tool Panel',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        for (
                                          var index = 0;
                                          index < editorToolSlots;
                                          index++
                                        ) ...[
                                          if (index > 0)
                                            const SizedBox(
                                              width: toolPanelSpacing,
                                            ),
                                          _ToolPanelSlotCard(
                                            isMoveMode: index == 0,
                                            tool: _toolPanel[index],
                                            size: tileExtent,
                                            onTap: index == 0
                                                ? null
                                                : () => _applyToolPanelEdit(
                                                    index,
                                                  ),
                                            onDelete: () {
                                              setState(() {
                                                _toolPanel[index] = null;
                                              });
                                            },
                                            onRotate: index == 0
                                                ? null
                                                : () =>
                                                      _cycleToolPanelDirection(
                                                        index,
                                                      ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolPanelSlotCard extends StatefulWidget {
  const _ToolPanelSlotCard({
    required this.isMoveMode,
    required this.tool,
    required this.size,
    this.onTap,
    required this.onDelete,
    this.onRotate,
  });

  final bool isMoveMode;
  final _BoardTool? tool;
  final double size;
  final VoidCallback? onTap;
  final VoidCallback onDelete;
  final VoidCallback? onRotate;

  @override
  State<_ToolPanelSlotCard> createState() => _ToolPanelSlotCardState();
}

class _ToolPanelSlotCardState extends State<_ToolPanelSlotCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBF3),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0x2A000000)),
          ),
          child: Stack(
            children: [
              Center(
                child: widget.isMoveMode
                    ? Icon(
                        Icons.open_with_rounded,
                        size: widget.size * 0.42,
                        color: const Color(0xFF5A544B),
                      )
                    : _EditorGlyph(tool: widget.tool, size: widget.size * 0.42),
              ),
              if (_hovered && !widget.isMoveMode && widget.tool != null)
                _HoverToolButtons(
                  showRotate: widget.tool!.canCycleDirection,
                  onDelete: widget.onDelete,
                  onRotate: widget.onRotate,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BoardCellTile extends StatefulWidget {
  const _BoardCellTile({
    required this.cell,
    required this.wall,
    required this.tileType,
    required this.tool,
    required this.pickupTool,
    required this.isSprite,
    required this.isTarget,
    required this.onTap,
    this.onDeleteTool,
    this.onRotateTool,
  });

  final _Cell cell;
  final bool wall;
  final EditorTileType? tileType;
  final _BoardTool? tool;
  final _BoardTool? pickupTool;
  final bool isSprite;
  final bool isTarget;
  final VoidCallback onTap;
  final VoidCallback? onDeleteTool;
  final VoidCallback? onRotateTool;

  @override
  State<_BoardCellTile> createState() => _BoardCellTileState();
}

class _BoardCellTileState extends State<_BoardCellTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final hasPlacedContent =
        widget.wall ||
        widget.tileType != null ||
        widget.tool != null ||
        widget.pickupTool != null ||
        widget.isSprite ||
        widget.isTarget;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          decoration: _editorTileDecoration(
            widget.tileType,
            hasPickup: widget.pickupTool != null,
          ),
          child: Stack(
            children: [
              if (widget.tool != null)
                Center(
                  child: _EditorBoardComponentView(
                    component: _editorBoardComponentFromTool(widget.tool!),
                    direction: widget.tool!.direction,
                  ),
                ),
              if (widget.wall)
                const Center(
                  child: _EditorBoardComponentView(
                    component: _EditorBoardComponent.wall,
                  ),
                ),
              if (widget.pickupTool != null)
                Center(
                  child: _EditorBoardComponentView(
                    component: _editorBoardComponentFromTool(
                      widget.pickupTool!,
                    ),
                    direction: widget.pickupTool!.direction,
                    isPickup: true,
                  ),
                ),
              if (widget.pickupTool != null)
                const Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _EditorDashedRoundedRectPainter(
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
              if (widget.isTarget)
                const Center(
                  child: _EditorBoardMarker(
                    assetPath: 'assets/images/target.png',
                    scale: 1.18,
                  ),
                ),
              if (widget.isSprite)
                const Center(
                  child: _EditorBoardMarker(
                    assetPath: 'assets/images/sprite.png',
                    scale: 1.34,
                  ),
                ),
              if (_hovered && hasPlacedContent && widget.onDeleteTool != null)
                _HoverToolButtons(
                  showRotate: widget.onRotateTool != null,
                  onDelete: widget.onDeleteTool!,
                  onRotate: widget.onRotateTool,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HoverToolButtons extends StatelessWidget {
  const _HoverToolButtons({
    required this.showRotate,
    required this.onDelete,
    this.onRotate,
  });

  final bool showRotate;
  final VoidCallback onDelete;
  final VoidCallback? onRotate;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (showRotate && onRotate != null)
          Positioned(
            left: 2,
            top: 2,
            child: _HoverIconButton(
              icon: Icons.rotate_right_rounded,
              onTap: onRotate!,
            ),
          ),
        Positioned(
          right: 2,
          top: 2,
          child: _HoverIconButton(icon: Icons.close_rounded, onTap: onDelete),
        ),
      ],
    );
  }
}

class _HoverIconButton extends StatelessWidget {
  const _HoverIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFDF7ED),
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 22,
          height: 22,
          child: Icon(icon, size: 14, color: const Color(0xFF4F463E)),
        ),
      ),
    );
  }
}

class _PaletteChip extends StatelessWidget {
  const _PaletteChip({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final EditorPaletteItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final previewTool = switch (item) {
      EditorPaletteItem.laser => const _BoardTool.laser('north'),
      EditorPaletteItem.fan => const _BoardTool.fan('north'),
      EditorPaletteItem.mirror => const _BoardTool.mirror('/'),
      EditorPaletteItem.bomb => const _BoardTool.simple('bomb'),
      EditorPaletteItem.torch => const _BoardTool.simple('torch'),
      EditorPaletteItem.bucket => const _BoardTool.simple('bucket'),
      EditorPaletteItem.hammer => const _BoardTool.simple('hammer'),
      EditorPaletteItem.wrench => const _BoardTool.wrench('clockwise'),
      _ => null,
    };

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        width: 76,
        height: 68,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF356859) : const Color(0xFFFFFBF3),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFF24473D) : const Color(0x22000000),
            width: 2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (item == EditorPaletteItem.erase)
              Icon(
                Icons.backspace_outlined,
                color: selected ? Colors.white : const Color(0xFF5A544B),
              )
            else if (item == EditorPaletteItem.wall)
              Image.asset(
                'assets/images/wall.png',
                width: 24,
                height: 24,
                fit: BoxFit.contain,
              )
            else if (item == EditorPaletteItem.heatPlateTile)
              const _PaletteTilePreview(tileType: EditorTileType.heatPlate)
            else if (item == EditorPaletteItem.freezePlateTile)
              const _PaletteTilePreview(tileType: EditorTileType.freezePlate)
            else if (item == EditorPaletteItem.spriteStart)
              Image.asset(
                'assets/images/sprite.png',
                width: 24,
                height: 24,
                fit: BoxFit.contain,
              )
            else if (item == EditorPaletteItem.target)
              Image.asset(
                'assets/images/target.png',
                width: 24,
                height: 24,
                fit: BoxFit.contain,
              )
            else
              _EditorGlyph(
                tool: previewTool,
                size: 22,
                colorOverride: selected ? Colors.white : null,
              ),
            const SizedBox(height: 6),
            Text(
              _paletteLabel(item),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : const Color(0xFF5A544B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _paletteLabel(EditorPaletteItem item) {
    return switch (item) {
      EditorPaletteItem.erase => 'Erase',
      EditorPaletteItem.wall => 'Wall',
      EditorPaletteItem.heatPlateTile => 'Heat Plate',
      EditorPaletteItem.freezePlateTile => 'Freeze Plate',
      EditorPaletteItem.laser => 'Laser',
      EditorPaletteItem.fan => 'Fan',
      EditorPaletteItem.mirror => 'Mirror',
      EditorPaletteItem.bomb => 'Bomb',
      EditorPaletteItem.torch => 'Torch',
      EditorPaletteItem.bucket => 'Bucket',
      EditorPaletteItem.hammer => 'Hammer',
      EditorPaletteItem.wrench => 'Wrench',
      EditorPaletteItem.spriteStart => 'Cubing Pig',
      EditorPaletteItem.target => 'Target',
    };
  }
}

class _EditorGlyph extends StatelessWidget {
  const _EditorGlyph({
    required this.tool,
    required this.size,
    this.colorOverride,
  });

  final _BoardTool? tool;
  final double size;
  final Color? colorOverride;

  @override
  Widget build(BuildContext context) {
    if (tool == null) {
      return SizedBox(width: size, height: size);
    }

    final assetPath = _editorToolAssetPath(tool!);
    if (assetPath != null) {
      return Image.asset(
        assetPath,
        width: tool!.type == 'bomb' ? size + 10 : size + 8,
        height: tool!.type == 'bomb' ? size + 10 : size + 8,
        fit: BoxFit.contain,
      );
    }

    final color = colorOverride ?? const Color(0xFF5A544B);
    return switch (tool!.type) {
      'laser' => const SizedBox.shrink(),
      'fan' => const SizedBox.shrink(),
      'mirror' => const SizedBox.shrink(),
      'wrench' => const SizedBox.shrink(),
      'torch' => const SizedBox.shrink(),
      'bucket' => const SizedBox.shrink(),
      'hammer' => const SizedBox.shrink(),
      _ => Icon(Icons.extension_rounded, size: size, color: color),
    };
  }
}

enum _EditorBoardComponent {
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

_EditorBoardComponent _editorBoardComponentFromTool(_BoardTool tool) {
  return switch (tool.type) {
    'laser' => _EditorBoardComponent.laser,
    'fan' => _EditorBoardComponent.fan,
    'mirror' =>
      tool.direction == '\\'
          ? _EditorBoardComponent.mirrorBackslash
          : _EditorBoardComponent.mirrorSlash,
    'bomb' => _EditorBoardComponent.bomb,
    'torch' => _EditorBoardComponent.torch,
    'bucket' => _EditorBoardComponent.bucket,
    'hammer' => _EditorBoardComponent.hammer,
    'wrench' =>
      tool.direction == 'counterclockwise'
          ? _EditorBoardComponent.wrenchCounterClockwise
          : _EditorBoardComponent.wrenchClockwise,
    _ => throw ArgumentError('Unknown editor tool type: ${tool.type}'),
  };
}

String? _editorToolAssetPath(_BoardTool tool) {
  return switch (tool.type) {
    'bomb' => 'assets/images/bomb.png',
    'fan' => switch (tool.direction ?? 'south') {
      'north' => 'assets/images/fan_north.png',
      'east' => 'assets/images/fan_east.png',
      'west' => 'assets/images/fan_west.png',
      _ => 'assets/images/fan_south.png',
    },
    'mirror' =>
      tool.direction == '\\'
          ? 'assets/images/mirror_backslash.png'
          : 'assets/images/mirror_slash.png',
    'torch' => 'assets/images/torch.png',
    'bucket' => 'assets/images/bucket.png',
    'hammer' => 'assets/images/hammer.png',
    'wrench' =>
      tool.direction == 'counterclockwise'
          ? 'assets/images/wrench_counterclockwise.png'
          : 'assets/images/wrench_clockwise.png',
    'laser' => switch (tool.direction ?? 'south') {
      'north' => 'assets/images/laser_north.png',
      'east' => 'assets/images/laser_east.png',
      'west' => 'assets/images/laser_west.png',
      _ => 'assets/images/laser_south.png',
    },
    _ => null,
  };
}

EditorTileType? _editorTileTypeFromString(String? value) {
  return switch (value) {
    'heat_plate' => EditorTileType.heatPlate,
    'freeze_plate' => EditorTileType.freezePlate,
    _ => null,
  };
}

String _editorTileTypeToString(EditorTileType type) {
  return switch (type) {
    EditorTileType.heatPlate => 'heat_plate',
    EditorTileType.freezePlate => 'freeze_plate',
  };
}

Color _editorTileBackgroundColor(
  EditorTileType? tileType, {
  required bool hasPickup,
}) {
  if (hasPickup) {
    return switch (tileType) {
      null => const Color(0xFFCFECCF),
      EditorTileType.heatPlate => const Color(0xFFDCEEC8),
      EditorTileType.freezePlate => const Color(0xFFBFE5D0),
    };
  }

  return switch (tileType) {
    null => const Color(0xFFF8F2E8),
    EditorTileType.heatPlate => const Color(0xFFFBE2CC),
    EditorTileType.freezePlate => const Color(0xFF6CAFD4),
  };
}

BoxDecoration _editorTileDecoration(
  EditorTileType? tileType, {
  required bool hasPickup,
}) {
  return BoxDecoration(
    color: _editorTileBackgroundColor(tileType, hasPickup: hasPickup),
    image: !hasPickup ? _editorTileDecorationImage(tileType) : null,
    borderRadius: BorderRadius.circular(8),
    border: Border.all(color: const Color(0x2A000000)),
  );
}

DecorationImage? _editorTileDecorationImage(EditorTileType? tileType) {
  return switch (tileType) {
    EditorTileType.heatPlate => const DecorationImage(
      image: AssetImage('assets/images/heat_plate.png'),
      fit: BoxFit.cover,
    ),
    EditorTileType.freezePlate => const DecorationImage(
      image: AssetImage('assets/images/freeze_plate.png'),
      fit: BoxFit.cover,
    ),
    null => null,
  };
}

class _PaletteTilePreview extends StatelessWidget {
  const _PaletteTilePreview({required this.tileType});

  final EditorTileType tileType;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 26,
      height: 26,
      child: DecoratedBox(
        decoration: _editorTileDecoration(tileType, hasPickup: false),
      ),
    );
  }
}

class _EditorBoardMarker extends StatelessWidget {
  const _EditorBoardMarker({required this.assetPath, required this.scale});

  final String assetPath;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final tileExtent = min(constraints.maxWidth, constraints.maxHeight);
        final size = tileExtent * scale;
        return OverflowBox(
          minWidth: 0,
          minHeight: 0,
          maxWidth: size,
          maxHeight: size,
          alignment: Alignment.center,
          child: SizedBox(
            width: size,
            height: size,
            child: Image.asset(assetPath, fit: BoxFit.contain),
          ),
        );
      },
    );
  }
}

class _EditorBoardComponentView extends StatelessWidget {
  const _EditorBoardComponentView({
    required this.component,
    this.direction,
    this.isPickup = false,
  });

  final _EditorBoardComponent component;
  final String? direction;
  final bool isPickup;

  @override
  Widget build(BuildContext context) {
    final baseColor = switch (component) {
      _EditorBoardComponent.wall =>
        isPickup ? const Color(0xFF9ED5F5) : const Color(0xFF5B5148),
      _EditorBoardComponent.laser => const Color(0xFF285C8E),
      _EditorBoardComponent.fan => const Color(0xFFD6E6EC),
      _EditorBoardComponent.mirrorSlash => const Color(0xFFD9F0FF),
      _EditorBoardComponent.mirrorBackslash => const Color(0xFFE7E1FF),
      _EditorBoardComponent.bomb => const Color(0xFF4B5058),
      _EditorBoardComponent.torch => const Color(0xFFF7B04D),
      _EditorBoardComponent.bucket => const Color(0xFFAED7F8),
      _EditorBoardComponent.hammer => const Color(0xFFDCDCDC),
      _EditorBoardComponent.wrenchClockwise => const Color(0xFFD7E6E1),
      _EditorBoardComponent.wrenchCounterClockwise => const Color(0xFFD7E6E1),
    };

    final borderColor = isPickup
        ? const Color(0xFF1F7AC9)
        : switch (component) {
            _EditorBoardComponent.wall => const Color(0xFF2E2924),
            _EditorBoardComponent.laser => const Color(0xFF123552),
            _EditorBoardComponent.fan => const Color(0xFF67818C),
            _EditorBoardComponent.mirrorSlash => const Color(0xFF7AA9C7),
            _EditorBoardComponent.mirrorBackslash => const Color(0xFF7B6BC7),
            _EditorBoardComponent.bomb => const Color(0xFF262A31),
            _EditorBoardComponent.torch => const Color(0xFFA04A12),
            _EditorBoardComponent.bucket => const Color(0xFF2D678E),
            _EditorBoardComponent.hammer => const Color(0xFF575757),
            _EditorBoardComponent.wrenchClockwise => const Color(0xFF5E716A),
            _EditorBoardComponent.wrenchCounterClockwise => const Color(
              0xFF5E716A,
            ),
          };

    return LayoutBuilder(
      builder: (context, constraints) {
        final tileExtent = min(constraints.maxWidth, constraints.maxHeight);
        final boxSize = component == _EditorBoardComponent.wall
            ? tileExtent
            : tileExtent * (isPickup ? 0.78 : 0.92);
        final glyphSize = boxSize * 0.66;

        return SizedBox(
          width: boxSize,
          height: boxSize,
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
              child: _EditorComponentGlyph(
                component: component,
                direction: direction,
                size: glyphSize,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EditorComponentGlyph extends StatelessWidget {
  const _EditorComponentGlyph({
    required this.component,
    this.direction,
    required this.size,
  });

  final _EditorBoardComponent component;
  final String? direction;
  final double size;

  @override
  Widget build(BuildContext context) {
    final assetPath = switch (component) {
      _EditorBoardComponent.wall => 'assets/images/wall.png',
      _EditorBoardComponent.fan => switch (direction ?? 'south') {
        'north' => 'assets/images/fan_north.png',
        'east' => 'assets/images/fan_east.png',
        'west' => 'assets/images/fan_west.png',
        _ => 'assets/images/fan_south.png',
      },
      _EditorBoardComponent.mirrorSlash => 'assets/images/mirror_slash.png',
      _EditorBoardComponent.mirrorBackslash =>
        'assets/images/mirror_backslash.png',
      _EditorBoardComponent.bomb => 'assets/images/bomb.png',
      _EditorBoardComponent.torch => 'assets/images/torch.png',
      _EditorBoardComponent.bucket => 'assets/images/bucket.png',
      _EditorBoardComponent.hammer => 'assets/images/hammer.png',
      _EditorBoardComponent.wrenchClockwise =>
        'assets/images/wrench_clockwise.png',
      _EditorBoardComponent.wrenchCounterClockwise =>
        'assets/images/wrench_counterclockwise.png',
      _EditorBoardComponent.laser => switch (direction ?? 'south') {
        'north' => 'assets/images/laser_north.png',
        'east' => 'assets/images/laser_east.png',
        'west' => 'assets/images/laser_west.png',
        _ => 'assets/images/laser_south.png',
      },
    };

    return SizedBox(
      width: component == _EditorBoardComponent.bomb ? size + 12 : size + 8,
      height: component == _EditorBoardComponent.bomb ? size + 12 : size + 8,
      child: Image.asset(assetPath, fit: BoxFit.contain),
    );
  }
}

class _EditorDashedRoundedRectPainter extends CustomPainter {
  const _EditorDashedRoundedRectPainter({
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
  bool shouldRepaint(covariant _EditorDashedRoundedRectPainter oldDelegate) {
    return color != oldDelegate.color ||
        strokeWidth != oldDelegate.strokeWidth ||
        dashLength != oldDelegate.dashLength ||
        gapLength != oldDelegate.gapLength ||
        radius != oldDelegate.radius ||
        inset != oldDelegate.inset;
  }
}

class _Cell {
  const _Cell(this.x, this.y);

  final int x;
  final int y;

  factory _Cell.fromJson(Map<String, dynamic> json) {
    return _Cell(json['x'] as int, json['y'] as int);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{'x': x, 'y': y};

  @override
  bool operator ==(Object other) {
    return other is _Cell && other.x == x && other.y == y;
  }

  @override
  int get hashCode => Object.hash(x, y);
}

class _BoardTool {
  const _BoardTool._(this.type, this.direction);

  const _BoardTool.simple(String type) : this._(type, null);
  const _BoardTool.laser(String direction) : this._('laser', direction);
  const _BoardTool.fan(String direction) : this._('fan', direction);
  const _BoardTool.mirror(String direction) : this._('mirror', direction);
  const _BoardTool.wrench(String direction) : this._('wrench', direction);

  final String type;
  final String? direction;

  factory _BoardTool.fromJson(Map<String, dynamic> json) {
    return _BoardTool._(json['type'] as String, json['direction'] as String?);
  }

  bool get canCycleDirection {
    return type == 'laser' ||
        type == 'fan' ||
        type == 'mirror' ||
        type == 'wrench';
  }

  _BoardTool cycled() {
    return switch (type) {
      'laser' => _BoardTool.laser(switch (direction) {
        'north' => 'east',
        'east' => 'south',
        'south' => 'west',
        'west' => 'north',
        _ => 'north',
      }),
      'fan' => _BoardTool.fan(switch (direction) {
        'north' => 'east',
        'east' => 'south',
        'south' => 'west',
        'west' => 'north',
        _ => 'north',
      }),
      'mirror' => _BoardTool.mirror(direction == '/' ? '\\' : '/'),
      'wrench' => _BoardTool.wrench(
        direction == 'counterclockwise' ? 'clockwise' : 'counterclockwise',
      ),
      _ => this,
    };
  }

  String get shortLabel {
    return switch (type) {
      'laser' => switch (direction) {
        'north' => 'Laser N',
        'east' => 'Laser E',
        'south' => 'Laser S',
        'west' => 'Laser W',
        _ => 'Laser',
      },
      'fan' => switch (direction) {
        'north' => 'Fan N',
        'east' => 'Fan E',
        'south' => 'Fan S',
        'west' => 'Fan W',
        _ => 'Fan',
      },
      'mirror' => 'Mirror ${direction ?? '/'}',
      'bomb' => 'Bomb',
      'torch' => 'Torch',
      'bucket' => 'Bucket',
      'hammer' => 'Hammer',
      'wrench' => direction == 'counterclockwise' ? 'Wrench CCW' : 'Wrench CW',
      _ => type,
    };
  }

  Map<String, dynamic> toJson({required _Cell position}) {
    return <String, dynamic>{
      'position': position.toJson(),
      'type': type,
      if (direction != null) 'direction': direction,
    };
  }

  Map<String, dynamic> toPanelJson({required int slot}) {
    return <String, dynamic>{
      'slot': slot,
      'type': type,
      if (direction != null) 'direction': direction,
    };
  }
}
