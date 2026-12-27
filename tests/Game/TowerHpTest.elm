module Game.TowerHpTest exposing (suite)

{-| Towers have HP and can be destroyed. These tests set tower HP with the
fixture `Game.setTowerHp`; sappers damaging towers in play is tested in
`SapperTest`.
-}

import Expect
import Fuzz
import Game exposing (Game, UnitSetup)
import Game.Battle exposing (TowerCondition(..))
import Game.Board exposing (Tile)
import Game.Hp as Hp
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Ticks as Ticks
import Game.Tower as Tower exposing (TowerKind(..))
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Random
import Test exposing (Test)


suite : Test
suite =
    Test.describe "tower HP"
        [ Test.test "every tower kind has at least 1 HP" <|
            \_ ->
                Tower.all
                    |> List.filter (\kind -> (Tower.stats kind).maxHp < 1)
                    |> Expect.equal []
        , Test.test "towers start the assault standing, at full HP and ready to fire" <|
            \_ ->
                Game.init Levels.twoRoads (Random.initialSeed 0)
                    |> Game.startAssault
                    |> Game.towers
                    |> List.map .condition
                    |> Expect.equal (List.map (\site -> Standing { hp = Hp.full (Tower.stats site.kind).maxHp, cooldown = Ticks.zero }) (Level.towers Levels.twoRoads))
        , Test.test "a destroyed tower never fires" <|
            \_ ->
                duel [ ramAt 3 ]
                    |> Game.setTowerHp towerTile 0
                    |> Game.steps 200
                    |> Expect.all
                        [ Game.units >> List.map (.hp >> Hp.left) >> Expect.equal [ (Unit.stats Ram).maxHp ]
                        , Game.shots >> Expect.equal []
                        ]
        , Test.test "a damaged tower that still stands keeps firing" <|
            \_ ->
                duel [ ramAt 3 ]
                    |> Game.setTowerHp towerTile 1
                    |> Game.steps 1
                    |> Game.units
                    |> List.map (\unit -> Hp.left unit.hp < (Unit.stats Ram).maxHp)
                    |> Expect.equal [ True ]
        , Test.test "HP of 0 or less means destroyed; HP above the maximum is kept at the maximum" <|
            \_ ->
                [ -5, 0, 1, 10000 ]
                    |> List.map (\hp -> duel [] |> Game.setTowerHp towerTile hp |> conditionAt towerTile)
                    |> Expect.equal
                        [ Just Destroyed
                        , Just Destroyed
                        , Just (Standing { hp = Hp.upTo archer.maxHp 1, cooldown = Ticks.zero })
                        , Just (Standing { hp = Hp.full archer.maxHp, cooldown = Ticks.zero })
                        ]
        , Test.test "setting HP while planning changes nothing (there are no towers on the field yet)" <|
            \_ ->
                let
                    planning : Game
                    planning =
                        Game.init oneTower (Random.initialSeed 0)
                in
                Game.setTowerHp towerTile 0 planning
                    |> Expect.equal planning
        , Test.test "a destroyed tower stays destroyed when the assault runs on" <|
            \_ ->
                duel [ ramAt 3 ]
                    |> Game.setTowerHp towerTile 0
                    |> Game.steps 300
                    |> conditionAt towerTile
                    |> Expect.equal (Just Destroyed)
        , Test.fuzz2 (Fuzz.intRange -50 200) (Fuzz.intRange 0 300) "a standing tower's HP stays between 1 and its maximum, and a destroyed tower never fires" <|
            \hp ticks ->
                let
                    after : Game
                    after =
                        duel [ ramAt 3, footmanAt 2 ]
                            |> Game.setTowerHp towerTile hp
                            |> Game.steps ticks
                in
                case conditionAt towerTile after of
                    Just (Standing standing) ->
                        (Hp.left standing.hp >= 1 && Hp.left standing.hp <= archer.maxHp)
                            |> Expect.equal True

                    Just Destroyed ->
                        Game.units after
                            |> List.map (.hp >> Hp.left)
                            |> Expect.equal [ (Unit.stats Ram).maxHp, (Unit.stats Footman).maxHp ]

                    Nothing ->
                        Expect.fail "the tower is missing"
        ]



-- HELPERS


towerTile : Tile
towerTile =
    { column = 3, row = 6 }


{-| A level with a single tower at (3, 6), next to the North lane's first leg.
-}
oneTower : Level
oneTower =
    Level.keepTowers (\site -> site.tile == towerTile) Levels.twoRoads


archer : Tower.Stats
archer =
    Tower.stats Archer


duel : List UnitSetup -> Game
duel fieldUnits =
    Game.assaultUnderWay
        { level = oneTower
        , seed = Random.initialSeed 42
        , budget = Level.budget oneTower
        , keepHp = 100
        , units = fieldUnits
        , waiting = []
        , shots = []
        }


conditionAt : Tile -> Game -> Maybe TowerCondition
conditionAt tile game =
    Game.towers game
        |> List.filter (\tower -> tower.tile == tile)
        |> List.head
        |> Maybe.map .condition


footmanAt : Float -> UnitSetup
footmanAt meters =
    { kind = Footman, lane = north, progress = Length.meters meters, hp = (Unit.stats Footman).maxHp }


ramAt : Float -> UnitSetup
ramAt meters =
    { kind = Ram, lane = north, progress = Length.meters meters, hp = (Unit.stats Ram).maxHp }


north : Lane
north =
    Level.lanes Levels.twoRoads
        |> List.filter (\lane -> Lane.name lane == "North")
        |> List.head
        |> Maybe.withDefault (Lane.fromDefinition { name = "missing", start = { column = 0, row = 0 }, legs = [] })
