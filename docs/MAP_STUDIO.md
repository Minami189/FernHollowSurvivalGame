# Fern Hollow Map Studio

Double-click **Fern Hollow - Map Studio.cmd** in the project folder. It uses Godot 4.8 and Node.js 22 or later. The launcher looks in Downloads for Godot. Set GODOT_BIN to the console executable if you move it.

## Paint directly in the world

The window starts at camp in a paused view of the playable scene. Right-drag to pan and use the wheel to zoom toward the pointer. **Overview** lets you click a location on the applied map to jump there. **Fit** frames the current draft.

1. Select **Paint water**. Hold the left button and drag a winding line for a river. Widen the brush with **]** or **+** and paint over the ends for pools. Use **[** or **−** to narrow the brush. The menu chooses the material automatically at the start of each stroke or lets you choose fresh water, swamp, ice canyon or lava.
2. **Fill land** cuts back a shoreline or opens a passage. The three ford strips are protected. Under **Layout**, drag the crossing itself if you need to move it.
3. Select a tree, mineable rock, boulder wall, vine, bush, stick or flint. Click where its base belongs. Drag for a row. Drag the base of one of your stamps with the matching tool to move it. The **Erase objects** brush clears placed objects and ordinary resources. Use **Layout** to edit the continuous mountain ridges.
4. Press **F5** or **Playtest**. Godot draws the final shoreline and opens a separate game near the center of your view. If that spot is blocked, it looks nearby and falls back to camp. Close the test game before testing again. The test profile is separate from regular journeys.

New water and changed paths use simplified preview graphics. The final bank textures, decoration and terrain effects appear in Playtest and after applying. Random resources, dens and wildlife can vary in a new game. Hand-placed resources stay at their assigned positions.

## Layout

Drag a trail or ridge across open ground. Click a segment to add a bend. Drag its handles to reshape it. Use Delete for one handle or Shift+Delete for the entire line. The main approach trail and the biome boundary endpoints are protected. Drag a pond by its center or resize it with the corner handle. Boss rooms, vaults, waterfalls, the lab, groves and outer starting-area den search locations have separate tools. Each ford slides along its own short stream. The large shallow basin follows the swamp boss position. Its island camp and ferry use fixed locations, so moving that arena far away requires adjusting the island and ferry coordinates in scripts/atlas.gd and scripts/progression.gd. Dragging a biome boundary changes the climate without adding a river. Keep their approaches clear.

## Keep versions

Edits autosave locally. Ctrl+Z and Ctrl+Y undo and redo. Choose a draft number and click **Save** to keep one of six layouts. **Load** opens it. **Files** opens the local map_drafts folder. **Reset to game** restores the currently applied layout in the editor. Choose **Original**, then **Load**, to return to the 14,400 × 14,400 open waterways layout. For a previous six-bridge session, choose **Earlier**, then **Load** to bring your edits onto the revised terrain.

**Apply to game** checks the trail clearance, ford traversal and access to objectives, then updates scripts/world_layout.gd, the atlas image and the 16 terrain sections. Wait for confirmation before starting a new game. If a check fails, inspect the status line and .godot/map-studio/checks.log. The prior files are backed up in .godot/map-studio/backup-* before replacement. Keep a numbered draft for long-term use because deleting Godot's cache removes those backups.

Each changed layout has its own save slots. Apply the original again to see the original saves. Use the same applied layout for every multiplayer participant. This tool edits the local project. It does not publish releases or change existing packaged copies.
