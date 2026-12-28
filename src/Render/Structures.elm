module Render.Structures exposing (entity, fullHeight, gatePostHeight, isRubble, mark, solids, studCount, tops, towerHealth)

{-| The keep, the defenders' towers and the gates of a level. A tower the
game says is destroyed is drawn as rubble, and a damaged one shorter. A gate
is drawn lower as it loses HP, and not at all once it has fallen,
unless the level rebuilds it: then its posts stand with an open gateway.

`Scene3d.block` and `Scene3d.cylinder` reuse one shared mesh per primitive
inside elm-3d-scene and only place it with a transform, so drawing many of
them does not build new meshes. Each block or cylinder is still its own
draw call (every tower kind is 3 and up to 3 studs, rubble 4, a gate 3).

-}

import Block3d
import Color
import Cone3d
import Cylinder3d
import Direction3d
import Game exposing (Game)
import Game.Battle as Battle exposing (TowerCondition(..))
import Game.Board as Board exposing (Tile)
import Game.Hp as Hp
import Game.Level as Level exposing (Keep, Level)
import Game.Tower exposing (Rank(..), TowerKind(..))
import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Point2d
import Point3d exposing (Point3d)
import Render.Picking as Picking
import Scene3d exposing (Entity)
import Scene3d.Material as Material
import Sphere3d


{-| The level's keep, the game's towers (every one standing while
planning) and its standing gates. A gate being rebuilt shows its
posts with an open gateway, so the player can see it will close.
-}
entity : Game -> Entity WorldCoordinates
entity game =
    let
        level : Level
        level =
            Game.level game
    in
    Scene3d.group
        (keep (Level.keep level)
            :: List.map
                (\given ->
                    if isRubble given then
                        rubble given.tile

                    else
                        Scene3d.group [ tower given.kind given.tile (towerHealth given), studs given ]
                )
                (Game.towers game)
            ++ List.map (\{ tile, hp } -> gate tile (max 0.15 (0.9 * Hp.fraction hp))) (Game.gates game)
            ++ List.map (\broken -> gate broken.gate.tile 0.05) (Game.brokenGates game)
        )


{-| The high points of a level's keep, towers and gates as they stand at
full HP: the top corners of a box around each, so the camera can keep
them all in view. Every wave's towers are included, wherever a reserve
may go, so the camera doesn't
move when reinforcements appear. Keep these in step with the drawing
functions below.
-}
tops : Level -> List (Point3d Meters WorldCoordinates)
tops level =
    let
        box : ( Float, Float ) -> Float -> Float -> List (Point3d Meters WorldCoordinates)
        box ( x, y ) halfWidth height =
            [ Point3d.meters (x - halfWidth) (y - halfWidth) height
            , Point3d.meters (x + halfWidth) (y - halfWidth) height
            , Point3d.meters (x - halfWidth) (y + halfWidth) height
            , Point3d.meters (x + halfWidth) (y + halfWidth) height
            ]

        center : Tile -> ( Float, Float )
        center tile =
            Point2d.toMeters (Board.tileCenter tile) |> (\{ x, y } -> ( x, y ))

        { southWest, northEast } =
            Level.keep level

        keepTop : List (Point3d Meters WorldCoordinates)
        keepTop =
            [ Point3d.meters (toFloat southWest.column) (toFloat southWest.row) keepHeight
            , Point3d.meters (toFloat (northEast.column + 1)) (toFloat southWest.row) keepHeight
            , Point3d.meters (toFloat southWest.column) (toFloat (northEast.row + 1)) keepHeight
            , Point3d.meters (toFloat (northEast.column + 1)) (toFloat (northEast.row + 1)) keepHeight
            ]

        siteTop : Level.TowerSite -> List (Point3d Meters WorldCoordinates)
        siteTop site =
            box (center site.tile) (halfWidthOf site.kind) (fullHeight site.kind)
    in
    keepTop
        ++ List.concatMap siteTop (Level.towers level ++ List.concatMap Level.waveSites (Level.waves level))
        ++ List.concatMap (\site -> box (center site.tile) 0.5 gatePostHeight) (Level.gates level)


{-| Half the width of a tower's widest part, in meters.
-}
halfWidthOf : TowerKind -> Float
halfWidthOf kind =
    case kind of
        Archer ->
            0.4

        Ballista ->
            0.42

        Cauldron ->
            0.4

        Lookout ->
            0.3

        Cannon ->
            0.42

        Mortar ->
            0.42

        Spire ->
            0.32

        Sniper ->
            0.34


{-| What the mouse can point at above the ground: a box around each
standing tower and gate, as tall as it is drawn now. Rubble is too low to
hide anything, so pointing at it is pointing at its tile.
-}
solids : Game.Game -> List Picking.Solid
solids game =
    (Game.towers game
        |> List.filter (isRubble >> not)
        |> List.map (\given -> { tile = given.tile, halfWidth = halfWidthOf given.kind, height = towerTop given.kind (towerHealth given) })
    )
        ++ List.map (\given -> { tile = given.tile, halfWidth = 0.5, height = gatePostHeight }) (Game.gates game)


{-| How tall a tower of this kind is drawn at full HP, in meters.
-}
fullHeight : TowerKind -> Float
fullHeight kind =
    towerTop kind 1


{-| The height of a tower's highest part when it has this share of its
HP left (0 to 1). Each tower's drawing below builds its parts down from
this, so `fullHeight`, `tops` and the health bars can't disagree with
the drawing.
-}
towerTop : TowerKind -> Float -> Float
towerTop kind health =
    let
        h : Float
        h =
            clamp 0 1 health
    in
    case kind of
        Archer ->
            -- base 0.3, a shaft from 0.3 to 1.1 m, cap 0.15
            0.3 + (0.3 + 0.8 * h) + 0.15

        Ballista ->
            -- a platform from 0.25 to 0.7 m, the bow 0.18 above it
            (0.25 + 0.45 * h) + 0.18

        Cauldron ->
            -- a wall from 0.15 to 0.5 m, the pot 0.3, the oil 0.03
            (0.15 + 0.35 * h) + 0.33

        Lookout ->
            -- base 0.2, a post from 0.4 to 1.6 m, the beacon 0.25
            0.2 + (0.4 + 1.2 * h) + 0.25

        Cannon ->
            -- a low bastion from 0.2 to 0.55 m, the barrel 0.26 above it
            (0.2 + 0.35 * h) + 0.26

        Mortar ->
            -- a round pit wall from 0.12 to 0.3 m, the tube 0.45 above it
            (0.12 + 0.18 * h) + 0.45

        Spire ->
            -- base 0.2, a rod from 0.3 to 1.2 m, the orb 0.3
            0.2 + (0.3 + 0.9 * h) + 0.3

        Sniper ->
            -- a square tower from 0.4 to 1.7 m, the roof 0.35
            (0.4 + 1.3 * h) + 0.35


{-| How tall a gate's stone posts are, in meters.
-}
gatePostHeight : Float
gatePostHeight =
    1.1


{-| How tall the keep is, to the top of its tower, in meters.
-}
keepHeight : Float
keepHeight =
    2.4


{-| Two stone posts at opposite corners of the tile and a wooden barrier
filling it. The barrier is 0.9 m tall at full HP and shrinks with damage
(never below 0.15 m, so a battered gate is still visible); a gate being
rebuilt has only a low sill (0.05 m).
-}
gate : Tile -> Float -> Entity WorldCoordinates
gate tile height =
    let
        { x, y } =
            Point2d.toMeters (Board.tileCenter tile)

        post : Float -> Float -> Entity WorldCoordinates
        post dx dy =
            Scene3d.block (Material.matte (Color.rgb255 110 106 116))
                (Block3d.from (Point3d.meters (x + dx - 0.1) (y + dy - 0.1) 0) (Point3d.meters (x + dx + 0.1) (y + dy + 0.1) gatePostHeight))
    in
    Scene3d.group
        [ Scene3d.block (Material.matte (Color.rgb255 120 78 40))
            (Block3d.from (Point3d.meters (x - 0.38) (y - 0.38) 0) (Point3d.meters (x + 0.38) (y + 0.38) height))
        , post -0.4 -0.4
        , post 0.4 0.4
        ]


{-| Whether a tower is destroyed, so it is drawn as rubble.

@test-helper: tests check the drawing follows the game's tower state.

-}
isRubble : Battle.Tower -> Bool
isRubble given =
    given.condition == Destroyed


{-| How much of its HP a tower has left, from 0 to 1.

@test-helper: tests check the drawing follows the game's tower HP.

-}
towerHealth : Battle.Tower -> Float
towerHealth { condition } =
    case condition of
        Standing { hp } ->
            Hp.fraction hp

        Destroyed ->
            0


keep : Keep -> Entity WorldCoordinates
keep corners =
    let
        west : Int
        west =
            corners.southWest.column

        south : Int
        south =
            corners.southWest.row

        east : Int
        east =
            corners.northEast.column

        north : Int
        north =
            corners.northEast.row

        -- Outer edges of the keep's tile rectangle, in meters.
        x0 : Float
        x0 =
            toFloat west

        y0 : Float
        y0 =
            toFloat south

        x1 : Float
        x1 =
            toFloat (east + 1)

        y1 : Float
        y1 =
            toFloat (north + 1)

        insetX : Float
        insetX =
            min 0.25 ((x1 - x0) / 2 - 0.1)

        insetY : Float
        insetY =
            min 0.9 ((y1 - y0) / 2 - 0.1)
    in
    Scene3d.group
        [ -- Walls: the whole rectangle, inset a little.
          Scene3d.block (Material.matte (Color.rgb255 120 116 128))
            (Block3d.from (Point3d.meters (x0 + 0.08) (y0 + 0.08) 0) (Point3d.meters (x1 - 0.08) (y1 - 0.08) 1.6))

        -- Tower on top: inset 0.25 m along x and 0.9 m along y (tuned for
        -- today's 1 x 3 keep), but never more than leaves 0.2 m of tower,
        -- so a smaller keep doesn't turn the block inside out.
        , Scene3d.block (Material.matte (Color.rgb255 92 70 110))
            (Block3d.from (Point3d.meters (x0 + insetX) (y0 + insetY) 1.6) (Point3d.meters (x1 - insetX) (y1 - insetY) keepHeight))
        ]


tower : TowerKind -> Tile -> Float -> Entity WorldCoordinates
tower kind tile health =
    case kind of
        Archer ->
            archerTower tile health

        Ballista ->
            ballista tile health

        Cauldron ->
            cauldron tile health

        Lookout ->
            lookout tile health

        Cannon ->
            cannon tile health

        Mortar ->
            mortar tile health

        Spire ->
            spire tile health

        Sniper ->
            sniper tile health


{-| A squat stone platform with a giant crossbow on top: a wooden stock
along the road's direction (east-west) and a red bow across it. Lower and
wider than the archer tower, and red instead of blue, so the two read
apart at a glance. The platform is 0.7 m tall at full HP and shrinks with
damage, down to 0.25 m.
-}
ballista : Tile -> Float -> Entity WorldCoordinates
ballista tile health =
    let
        { x, y } =
            Point2d.toMeters (Board.tileCenter tile)

        -- The platform's top; the bow reaches `towerTop`.
        top : Float
        top =
            towerTop Ballista health - 0.18
    in
    Scene3d.group
        [ Scene3d.block (Material.matte (Color.rgb255 104 98 104))
            (Block3d.from (Point3d.meters (x - 0.42) (y - 0.42) 0) (Point3d.meters (x + 0.42) (y + 0.42) top))
        , Scene3d.block (Material.matte (Color.rgb255 120 84 48))
            (Block3d.from (Point3d.meters (x - 0.4) (y - 0.07) top) (Point3d.meters (x + 0.35) (y + 0.07) (top + 0.14)))
        , Scene3d.block (Material.matte (Color.rgb255 160 52 40))
            (Block3d.from (Point3d.meters (x - 0.3) (y - 0.4) (top + 0.04)) (Point3d.meters (x - 0.18) (y + 0.4) (top + 0.18)))
        ]


{-| A low round stone wall with a black iron pot on it and glowing orange
oil on top: short and dark, unlike the tall archer tower and the
red-bowed ballista. The wall is 0.5 m tall at full HP and shrinks with
damage, down to 0.15 m.
-}
cauldron : Tile -> Float -> Entity WorldCoordinates
cauldron tile health =
    let
        { x, y } =
            Point2d.toMeters (Board.tileCenter tile)

        -- The pot and oil (0.33 m) sit on the wall and reach `towerTop`.
        wall : Float
        wall =
            towerTop Cauldron health - 0.33
    in
    Scene3d.group
        [ Scene3d.cylinder (Material.matte (Color.rgb255 100 96 102))
            (Cylinder3d.startingAt (Point3d.meters x y 0)
                Direction3d.positiveZ
                { radius = Length.meters 0.4, length = Length.meters wall }
            )
        , Scene3d.cylinder (Material.matte (Color.rgb255 40 38 44))
            (Cylinder3d.startingAt (Point3d.meters x y wall)
                Direction3d.positiveZ
                { radius = Length.meters 0.3, length = Length.meters 0.3 }
            )
        , Scene3d.cylinder (Material.matte (Color.rgb255 240 140 40))
            (Cylinder3d.startingAt (Point3d.meters x y (wall + 0.3))
                Direction3d.positiveZ
                { radius = Length.meters 0.24, length = Length.meters 0.03 }
            )
        ]


{-| A slim wooden watchtower on a small stone base, with a yellow beacon on
top: the tallest tower, thin where the archer tower is stout, so it reads
as the one that watches rather than shoots. The post is 1.6 m tall at full
HP and shrinks with damage, down to 0.4 m.
-}
lookout : Tile -> Float -> Entity WorldCoordinates
lookout tile health =
    let
        { x, y } =
            Point2d.toMeters (Board.tileCenter tile)

        -- The base (0.2 m), the post, then the beacon (0.25 m) to `towerTop`.
        post : Float
        post =
            towerTop Lookout health - 0.45
    in
    Scene3d.group
        [ Scene3d.block (Material.matte (Color.rgb255 96 92 100))
            (Block3d.from (Point3d.meters (x - 0.3) (y - 0.3) 0) (Point3d.meters (x + 0.3) (y + 0.3) 0.2))
        , Scene3d.block (Material.matte (Color.rgb255 128 92 56))
            (Block3d.from (Point3d.meters (x - 0.1) (y - 0.1) 0.2) (Point3d.meters (x + 0.1) (y + 0.1) (0.2 + post)))
        , Scene3d.block (Material.matte (Color.rgb255 240 200 60))
            (Block3d.from (Point3d.meters (x - 0.2) (y - 0.2) (0.2 + post)) (Point3d.meters (x + 0.2) (y + 0.2) (0.45 + post)))
        ]


{-| A low, wide bastion of pale stone with a long black barrel lying on it,
a brass band at its mouth.
-}
cannon : Tile -> Float -> Entity WorldCoordinates
cannon tile health =
    let
        { x, y } =
            Point2d.toMeters (Board.tileCenter tile)

        top : Float
        top =
            towerTop Cannon health - 0.26
    in
    Scene3d.group
        [ Scene3d.block (Material.matte (Color.rgb255 168 160 146))
            (Block3d.from (Point3d.meters (x - 0.42) (y - 0.42) 0) (Point3d.meters (x + 0.42) (y + 0.42) top))
        , Scene3d.block (Material.matte (Color.rgb255 34 34 40))
            (Block3d.from (Point3d.meters (x - 0.4) (y - 0.12) top) (Point3d.meters (x + 0.34) (y + 0.12) (top + 0.24)))
        , Scene3d.block (Material.matte (Color.rgb255 206 150 56))
            (Block3d.from (Point3d.meters (x - 0.42) (y - 0.14) top) (Point3d.meters (x - 0.32) (y + 0.14) (top + 0.26)))
        ]


{-| A shallow round pit with a short, fat tube standing in it and its dark
mouth on top: the lowest tower.
-}
mortar : Tile -> Float -> Entity WorldCoordinates
mortar tile health =
    let
        { x, y } =
            Point2d.toMeters (Board.tileCenter tile)

        wall : Float
        wall =
            towerTop Mortar health - 0.45

        ring : Float -> Float -> Float -> Color.Color -> Entity WorldCoordinates
        ring radius bottom height color =
            Scene3d.cylinder (Material.matte color)
                (Cylinder3d.startingAt (Point3d.meters x y bottom) Direction3d.positiveZ { radius = Length.meters radius, length = Length.meters height })
    in
    Scene3d.group
        [ ring 0.42 0 wall (Color.rgb255 150 120 84)
        , ring 0.22 wall 0.42 (Color.rgb255 92 104 84)
        , ring 0.16 (wall + 0.42) 0.03 (Color.rgb255 16 16 18)
        ]


{-| A thin copper rod on a dark base with a glowing violet orb.
-}
spire : Tile -> Float -> Entity WorldCoordinates
spire tile health =
    let
        { x, y } =
            Point2d.toMeters (Board.tileCenter tile)

        orb : Float
        orb =
            towerTop Spire health - 0.15
    in
    Scene3d.group
        [ Scene3d.block (Material.matte (Color.rgb255 58 54 74))
            (Block3d.from (Point3d.meters (x - 0.32) (y - 0.32) 0) (Point3d.meters (x + 0.32) (y + 0.32) 0.2))
        , Scene3d.cylinder (Material.matte (Color.rgb255 190 110 64))
            (Cylinder3d.startingAt (Point3d.meters x y 0.2) Direction3d.positiveZ { radius = Length.meters 0.07, length = Length.meters (orb - 0.2) })
        , Scene3d.sphere (Material.color (Color.rgb255 190 150 255))
            (Sphere3d.atPoint (Point3d.meters x y orb) (Length.meters 0.15))
        ]


{-| A tall square tower, wider than the lookout's post, under a pointed
green roof with a dark window.
-}
sniper : Tile -> Float -> Entity WorldCoordinates
sniper tile health =
    let
        { x, y } =
            Point2d.toMeters (Board.tileCenter tile)

        top : Float
        top =
            towerTop Sniper health - 0.35
    in
    Scene3d.group
        [ Scene3d.block (Material.matte (Color.rgb255 176 168 156))
            (Block3d.from (Point3d.meters (x - 0.22) (y - 0.22) 0) (Point3d.meters (x + 0.22) (y + 0.22) top))
        , Scene3d.block (Material.matte (Color.rgb255 24 24 30))
            (Block3d.from (Point3d.meters (x - 0.12) (y - 0.24) (top - 0.24)) (Point3d.meters (x + 0.12) (y + 0.24) (top - 0.08)))
        , Scene3d.cone (Material.matte (Color.rgb255 52 120 82))
            (Cone3d.startingAt (Point3d.meters x y top) Direction3d.positiveZ { radius = Length.meters 0.34, length = Length.meters 0.35 })
        ]


{-| The mark over the tower the sappers go for: a red arrowhead pointing
down at it.
-}
mark : Battle.Tower -> Entity WorldCoordinates
mark given =
    let
        { x, y } =
            Point2d.toMeters (Board.tileCenter given.tile)

        tip : Float
        tip =
            towerTop given.kind (towerHealth given) + 0.3
    in
    Scene3d.cone (Material.color (Color.rgb255 235 60 48))
        (Cone3d.startingAt (Point3d.meters x y (tip + 0.4)) Direction3d.negativeZ { radius = Length.meters 0.2, length = Length.meters 0.4 })


{-| How many gold studs a tower shows: none at rank I, two at II, three at III.
-}
studCount : Rank -> Int
studCount rank =
    case rank of
        RankOne ->
            0

        RankTwo ->
            2

        RankThree ->
            3


{-| A tower's rank, as a row of gold studs along the south edge of its tile,
which faces the camera.
-}
studs : Battle.Tower -> Entity WorldCoordinates
studs given =
    let
        { x, y } =
            Point2d.toMeters (Board.tileCenter given.tile)

        count : Int
        count =
            studCount given.rank

        stud : Int -> Entity WorldCoordinates
        stud i =
            let
                left : Float
                left =
                    x + 0.24 * (toFloat i - toFloat (count - 1) / 2) - 0.08
            in
            Scene3d.block (Material.color (Color.rgb255 255 205 70))
                (Block3d.from (Point3d.meters left (y - 0.5) 0) (Point3d.meters (left + 0.16) (y - 0.43) 0.2))
    in
    Scene3d.group (List.map stud (List.range 0 (count - 1)))


{-| What is left of a tower: its stone base, lower, and a few fallen blocks.
-}
rubble : Tile -> Entity WorldCoordinates
rubble tile =
    let
        { x, y } =
            Point2d.toMeters (Board.tileCenter tile)

        stone : Float -> Float -> Float -> Entity WorldCoordinates
        stone dx dy size =
            Scene3d.block (Material.matte (Color.rgb255 120 114 110))
                (Block3d.from (Point3d.meters (x + dx - size) (y + dy - size) 0.15) (Point3d.meters (x + dx + size) (y + dy + size) (0.15 + 2 * size)))
    in
    Scene3d.group
        [ Scene3d.block (Material.matte (Color.rgb255 78 74 80))
            (Block3d.from (Point3d.meters (x - 0.4) (y - 0.4) 0) (Point3d.meters (x + 0.4) (y + 0.4) 0.15))
        , stone -0.15 0.1 0.12
        , stone 0.18 -0.05 0.09
        , stone 0.02 -0.2 0.07
        ]


{-| A stone base, a round shaft and a blue cap. The shaft is 1.1 m tall at
full HP and shrinks as the tower is damaged, down to 0.3 m.
-}
archerTower : Tile -> Float -> Entity WorldCoordinates
archerTower tile health =
    let
        { x, y } =
            Point2d.toMeters (Board.tileCenter tile)

        -- The base (0.3 m), the shaft, then the cap (0.15 m) to `towerTop`.
        shaft : Float
        shaft =
            towerTop Archer health - 0.45
    in
    Scene3d.group
        [ Scene3d.block (Material.matte (Color.rgb255 96 92 100))
            (Block3d.from (Point3d.meters (x - 0.4) (y - 0.4) 0) (Point3d.meters (x + 0.4) (y + 0.4) 0.3))
        , Scene3d.cylinder (Material.matte (Color.rgb255 140 136 146))
            (Cylinder3d.startingAt (Point3d.meters x y 0.3)
                Direction3d.positiveZ
                { radius = Length.meters 0.3, length = Length.meters shaft }
            )
        , Scene3d.cylinder (Material.matte (Color.rgb255 70 90 140))
            (Cylinder3d.startingAt (Point3d.meters x y (0.3 + shaft))
                Direction3d.positiveZ
                { radius = Length.meters 0.36, length = Length.meters 0.15 }
            )
        ]
