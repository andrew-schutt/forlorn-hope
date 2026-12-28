module Game.Levels exposing (all, approach, boilingOil, chapter, chapters, crossroads, downTheBarrel, drawingFire, fallingFire, gatehouse, gauntlet, heavyBolts, killZone, lastKeep, longWay, lookout, marksman, outOfReach, reinforcements, sappersRoad, shieldWall, tarRoad, theReserve, theStorm, twoRoads, watch)

{-| The built-in levels, in campaign order, and the chapters that group them.
This is data: what a level is, and the rules it must keep, are in
`Game.Level`.

Each level's comment says what it teaches and why its numbers are what they
are. To add a level, see `CONTRIBUTING.md`.

-}

import Game.Command exposing (Command(..))
import Game.Lane as Lane exposing (Heading(..))
import Game.Level as Level exposing (GateRepair(..), Level, noLimits)
import Game.Ticks as Ticks
import Game.Tower exposing (Rank(..), TowerKind(..))
import Game.Unit exposing (UnitKind(..))


{-| Every level built into the game, in campaign order. Built-in levels are
written with `Level.builtIn`, not through `fromDefinition`,
so a test checks that each one in this list would pass it. Add new built-in
levels here.
-}
all : List Level
all =
    [ approach, twoRoads, longWay, killZone, gatehouse, drawingFire, shieldWall, sappersRoad, outOfReach, heavyBolts, boilingOil, tarRoad, lookout, gauntlet, reinforcements, downTheBarrel, fallingFire, theStorm, marksman, crossroads, theReserve, watch, lastKeep ]


{-| The built-in levels grouped by what they teach, in campaign order, for
the list of levels. A test checks they hold `all`, each level once.
-}
chapters : List { title : String, levels : List Level }
chapters =
    [ { title = "Learning the siege", levels = [ approach, twoRoads, longWay, killZone, gatehouse ] }
    , { title = "Your new troops", levels = [ drawingFire, shieldWall, sappersRoad, outOfReach ] }
    , { title = "Their new defences", levels = [ heavyBolts, boilingOil, tarRoad, lookout ] }
    , { title = "Engines of war", levels = [ gauntlet, reinforcements, downTheBarrel, fallingFire, theStorm ] }
    , { title = "The last lines", levels = [ marksman, crossroads, theReserve, watch, lastKeep ] }
    ]


{-| The title of the chapter holding this level, if a built-in one does.
-}
chapter : Level -> Maybe String
chapter given =
    chapters
        |> List.filter (\candidate -> List.member given candidate.levels)
        |> List.head
        |> Maybe.map .title


{-| Level 1. One straight road and two towers, footmen only: the player
learns to order units and start the assault. Ten footmen win; five don't.
-}
approach : Level
approach =
    Level.builtIn
        { name = "The Approach"
        , briefing = "One road, two archer towers, and the keep at the end of it."
        , units = ( Footman, [] )
        , size = { columns = 11, rows = 7 }
        , lanes = ( Lane.fromDefinition { name = "Road", start = { column = 0, row = 3 }, legs = [ ( East, 9 ) ] }, [] )
        , keep = { southWest = { column = 10, row = 2 }, northEast = { column = 10, row = 4 } }
        , keepHp = 50
        , budget = 100
        , towers =
            [ { tile = { column = 3, row = 5 }, kind = Archer, rank = RankOne }
            , { tile = { column = 7, row = 1 }, kind = Archer, rank = RankOne }
            ]
        , gates = []
        , holdLimit = Ticks.fromInt (30 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = []
        , goals = { budgetLeft = 20, survivors = 8 }
        }


{-| Level 2, the first level ever built: two lanes, North and South, six
towers. Teaches reading the defence and committing to one lane: two
towers watch only the North road and four the South (two of them shared
with the North road in the middle), so 24 footmen down the North road
win, and the same army down the South road, or split across both, loses.
Phase 11 moved the tower at (11, 6) to (12, 2): with the roads even and
rams hitting the keep for 10, footmen split across both roads beat any
army committed to one (DECISIONS, Phase 11).
-}
twoRoads : Level
twoRoads =
    Level.builtIn
        { name = "Two Roads"
        , briefing = "Two lanes, six towers. Choose where to strike."
        , units = ( Footman, [ Ram ] )
        , size = { columns = 15, rows = 9 }
        , lanes =
            ( Lane.fromDefinition { name = "North", start = { column = 0, row = 7 }, legs = [ ( East, 8 ), ( South, 2 ), ( East, 5 ) ] }
            , [ Lane.fromDefinition { name = "South", start = { column = 0, row = 1 }, legs = [ ( East, 5 ), ( North, 2 ), ( East, 8 ) ] } ]
            )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 120
        , budget = 240
        , towers =
            [ { tile = { column = 3, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 3, row = 2 }, kind = Archer, rank = RankOne }
            , { tile = { column = 7, row = 4 }, kind = Archer, rank = RankOne }
            , { tile = { column = 10, row = 4 }, kind = Archer, rank = RankOne }
            , { tile = { column = 11, row = 2 }, kind = Archer, rank = RankOne }
            , { tile = { column = 12, row = 2 }, kind = Archer, rank = RankOne }
            ]
        , gates = []
        , holdLimit = Ticks.fromInt (45 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = []
        , goals = { budgetLeft = 30, survivors = 14 }
        }


{-| Level 3. The Short lane runs straight past five towers; the Long lane
zig-zags past only two. 20 footmen down the Long lane win; anything sent
down the Short lane, or split between them, dies. Rams alone
can't take the keep, so they need no limit (`SpamTest`).
-}
longWay : Level
longWay =
    Level.builtIn
        { name = "The Long Way"
        , briefing = "The short road runs past five towers. The long road winds past two."
        , units = ( Footman, [ Ram ] )
        , size = { columns = 15, rows = 9 }
        , lanes =
            ( Lane.fromDefinition { name = "Short", start = { column = 0, row = 5 }, legs = [ ( East, 13 ) ] }
            , [ Lane.fromDefinition
                    { name = "Long"
                    , start = { column = 0, row = 2 }
                    , legs = [ ( East, 3 ), ( South, 2 ), ( East, 4 ), ( North, 2 ), ( East, 3 ), ( South, 2 ), ( East, 3 ), ( North, 4 ) ]
                    }
              ]
            )
        , keep = { southWest = { column = 14, row = 4 }, northEast = { column = 14, row = 6 } }
        , keepHp = 120
        , budget = 200
        , towers =
            [ { tile = { column = 2, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 5, row = 4 }, kind = Archer, rank = RankOne }
            , { tile = { column = 7, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 9, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 11, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 5, row = 1 }, kind = Archer, rank = RankOne }
            , { tile = { column = 12, row = 2 }, kind = Archer, rank = RankOne }
            ]
        , gates = []
        , holdLimit = Ticks.fromInt (45 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = []
        , goals = { budgetLeft = 10, survivors = 13 }
        }


{-| Level 4. Both lanes run side by side between two rows of three towers,
level with each other, so either road plays the same. Footmen are shot to
pieces there; rams can take it. Rams are limited to 5 and footmen to 18,
and the budget buys exactly that: 5 rams then 18 footmen down either road
win; footmen first, rams alone, footmen alone, and armies split across
both roads lose. (Phase 7 retune: the north row stood one tile further
from the keep, and the par army won only 8 of 20 on the North road; with
the rows level, 24 footmen split across both roads won 12 of 50, hence
the footman limit. Phase 11: once the ram hit the keep for 10, not 40,
the footmen behind the rams do the keep's damage, so the keep went from
120 to 90 HP and the budget from 240 to 330, and the footman limit from
20 to 18 so footmen split across both roads still lose.)
-}
killZone : Level
killZone =
    Level.builtIn
        { name = "Kill Zone"
        , briefing = "Both roads run between two rows of three towers, and whatever walks in front takes the arrows."
        , units = ( Footman, [ Ram ] )
        , size = { columns = 15, rows = 9 }
        , lanes =
            ( Lane.fromDefinition { name = "North", start = { column = 0, row = 7 }, legs = [ ( East, 5 ), ( South, 2 ), ( East, 8 ) ] }
            , [ Lane.fromDefinition { name = "South", start = { column = 0, row = 1 }, legs = [ ( East, 5 ), ( North, 3 ), ( East, 8 ) ] } ]
            )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 90
        , budget = 330
        , towers =
            [ { tile = { column = 8, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 10, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 12, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 8, row = 3 }, kind = Archer, rank = RankOne }
            , { tile = { column = 10, row = 3 }, kind = Archer, rank = RankOne }
            , { tile = { column = 12, row = 3 }, kind = Archer, rank = RankOne }
            ]
        , gates = []
        , holdLimit = Ticks.fromInt (45 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = { noLimits | ram = Just 5, footman = Just 18 }
        , waves = []
        , commands = []
        , goals = { budgetLeft = 40, survivors = 11 }
        }


{-| Level 5. A 500 HP gate bars the Gated lane, with two towers covering it,
(6, 4) and (8, 2); (10, 4) covers the stretch after the gate and the Open
lane. The Open lane runs past five towers. Footmen (2 damage a second
each) die at the gate before it falls; rams (30 a second) break it. 4 rams
with 8 footmen win; rams alone break the gate and die at the keep. (Phase 11: the keep went from 120 to 60 HP when the ram's keep
damage went from 40 to 10; the same army wins.)
-}
gatehouse : Level
gatehouse =
    Level.builtIn
        { name = "The Gatehouse"
        , briefing = "A 500 HP gate bars the Gated lane. The Open lane has no gate, but more towers watch it."
        , units = ( Footman, [ Ram ] )
        , size = { columns = 15, rows = 9 }
        , lanes =
            ( Lane.fromDefinition { name = "Open", start = { column = 0, row = 7 }, legs = [ ( East, 8 ), ( South, 2 ), ( East, 5 ) ] }
            , [ Lane.fromDefinition { name = "Gated", start = { column = 0, row = 1 }, legs = [ ( East, 5 ), ( North, 2 ), ( East, 8 ) ] } ]
            )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 60
        , budget = 200
        , towers =
            [ { tile = { column = 3, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 6, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 9, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 10, row = 4 }, kind = Archer, rank = RankOne }
            , { tile = { column = 12, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 8, row = 2 }, kind = Archer, rank = RankOne }
            , { tile = { column = 6, row = 4 }, kind = Archer, rank = RankOne }
            ]
        , gates = [ { tile = { column = 7, row = 3 }, hp = 500 } ]
        , holdLimit = Ticks.fromInt (45 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = []
        , goals = { budgetLeft = 20, survivors = 9 }
        }


{-| Level 6, the scout's level. One road, four towers bunched near the
keep. Towers shoot the nearest unit, and scouts are fast: sent after the
footmen, they catch up just as the column reaches the towers, and take
arrows meant for the footmen. 10 footmen then 10 scouts win; the same
units with the scouts first lose (the scouts run ahead and die alone), and
so do footmen alone or scouts alone.
-}
drawingFire : Level
drawingFire =
    Level.builtIn
        { name = "Drawing Fire"
        , briefing = "Four archer towers wait together near the keep. Each shoots the nearest unit, and whatever reaches them first takes every arrow."
        , units = ( Footman, [ Scout ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( Lane.fromDefinition { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 40
        , budget = 150
        , towers =
            [ { tile = { column = 10, row = 3 }, kind = Archer, rank = RankOne }
            , { tile = { column = 11, row = 5 }, kind = Archer, rank = RankOne }
            , { tile = { column = 12, row = 3 }, kind = Archer, rank = RankOne }
            , { tile = { column = 12, row = 5 }, kind = Archer, rank = RankOne }
            ]
        , gates = []
        , holdLimit = Ticks.fromInt (30 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = [ Rally ]
        , goals = { budgetLeft = 30, survivors = 12 }
        }


{-| Level 7, the shieldbearer's level. One road, barred by a 500 HP gate
with four towers around it, all of which cover the spot where units stop.
A tower must shoot a shieldbearer in range, so shieldbearers at the gate
take every arrow while the rams break it. Shieldbearers are faster than
rams, so sent after them they arrive together. 4 rams, then 4
shieldbearers, then 6 footmen win; the same units with the shieldbearers
first lose (they reach the gate alone), and so do footmen alone. (Phase 11:
the keep went from 60 to 40 HP when the ram's keep damage went from 40 to

1.  Rams alone no longer won, so their limit went. Phase 12: back to 60 HP,
    with 20 more budget for two more footmen, so that 8 rams alone lose however
    they are trained.)

-}
shieldWall : Level
shieldWall =
    Level.builtIn
        { name = "Shield Wall"
        , briefing = "A 500 HP gate bars the road, and all four towers cover the spot where the attackers stop to break it."
        , units = ( Footman, [ Ram, Shieldbearer ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( Lane.fromDefinition { name = "Gated", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 60
        , budget = 260
        , towers =
            [ { tile = { column = 6, row = 3 }, kind = Archer, rank = RankOne }
            , { tile = { column = 6, row = 5 }, kind = Archer, rank = RankOne }
            , { tile = { column = 8, row = 3 }, kind = Archer, rank = RankOne }
            , { tile = { column = 8, row = 5 }, kind = Archer, rank = RankOne }
            ]
        , gates = [ { tile = { column = 7, row = 4 }, hp = 500 } ]
        , holdLimit = Ticks.fromInt (30 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = [ Rally ]
        , goals = { budgetLeft = 40, survivors = 11 }
        }


{-| Level 8, the sapper's level. One road with six towers along it, every
one beside the road, alternating sides. A sapper stops at the first
standing tower beside its road and tears it down. Sent first, sappers
clear towers one after another and the footmen behind them walk through
the gaps: 4 sappers then 10 footmen win. The same units with the footmen
first lose, and so do footmen alone, sappers alone, and shieldbearers
leading footmen.
-}
sappersRoad : Level
sappersRoad =
    Level.builtIn
        { name = "Sappers' Road"
        , briefing = "Six towers stand right beside the road, close enough to touch, and shoot whatever walks past."
        , units = ( Footman, [ Scout, Shieldbearer, Sapper ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( Lane.fromDefinition { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 60
        , budget = 200
        , towers =
            [ { tile = { column = 3, row = 5 }, kind = Archer, rank = RankOne }
            , { tile = { column = 5, row = 3 }, kind = Archer, rank = RankOne }
            , { tile = { column = 7, row = 5 }, kind = Archer, rank = RankOne }
            , { tile = { column = 9, row = 3 }, kind = Archer, rank = RankOne }
            , { tile = { column = 11, row = 5 }, kind = Archer, rank = RankOne }
            , { tile = { column = 12, row = 3 }, kind = Archer, rank = RankOne }
            ]
        , gates = []
        , holdLimit = Ticks.fromInt (30 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = [ Rally ]
        , goals = { budgetLeft = 20, survivors = 9 }
        }


{-| Level 9, the catapult's level. One road with three pairs of towers,
each two tiles back from the road on either side: close enough for an
archer (2.5 m) to cover the road, too far for a sapper to reach. A
catapult (3.5 m) hits them from further out than they hit back, and fires
as it walks. 3 catapults, then a shieldbearer and 9 footmen win; the same
units with the footmen first lose, and so do footmen alone and sappers
leading footmen. The keep's 110 HP is more than the 5 catapults the budget
buys can take (20 each), so catapults need company. (It was 60 until
2026-12-26, when catapults alone won with money to spare.)
-}
outOfReach : Level
outOfReach =
    Level.builtIn
        { name = "Out of Reach"
        , briefing = "Six towers stand two tiles back from the road: out of reach of anything that stops beside it, yet their arrows cover all of it."
        , units = ( Footman, [ Scout, Shieldbearer, Sapper, Catapult ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( Lane.fromDefinition { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 110
        , budget = 250
        , towers =
            [ { tile = { column = 4, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 4, row = 2 }, kind = Archer, rank = RankOne }
            , { tile = { column = 8, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 8, row = 2 }, kind = Archer, rank = RankOne }
            , { tile = { column = 11, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 11, row = 2 }, kind = Archer, rank = RankOne }
            ]
        , gates = []
        , holdLimit = Ticks.fromInt (30 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = [ Rally ]
        , goals = { budgetLeft = 15, survivors = 10 }
        }


{-| Level 10, the ballista's level. One road with two pairs of ballistas,
each two tiles back from the road. A ballista bolt takes half of any
unit's maximum HP, so a ram falls to two bolts as fast as a footman does:
costly units are wasted here, and numbers win. 20 footmen win; 6 rams
with 2 footmen, and 4 rams with 8 footmen, lose. With
archer towers in the same places, the lesson flips: the rams win and the
footmen lose. Every unit is offered, so the choice is the player's.
(Phase 11: the keep went from 80 to 70 HP when the ram's keep damage
went from 40 to 10, so the rams still win against archers.)
-}
heavyBolts : Level
heavyBolts =
    Level.builtIn
        { name = "Heavy Bolts"
        , briefing = "Ballistas take half of a unit's full strength with every bolt, however tough it is."
        , units = ( Footman, [ Ram, Scout, Shieldbearer, Sapper, Catapult ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( Lane.fromDefinition { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 70
        , budget = 200
        , towers =
            [ { tile = { column = 5, row = 2 }, kind = Ballista, rank = RankOne }
            , { tile = { column = 5, row = 6 }, kind = Ballista, rank = RankOne }
            , { tile = { column = 10, row = 2 }, kind = Ballista, rank = RankOne }
            , { tile = { column = 10, row = 6 }, kind = Ballista, rank = RankOne }
            ]
        , gates = []
        , holdLimit = Ticks.fromInt (30 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = noLimits
        , waves = []
        , commands = [ Rally ]
        , goals = { budgetLeft = 40, survivors = 16 }
        }


{-| Level 11, the cauldron's level. One road barred by a 300 HP gate, with
four oil cauldrons around it, every one covering the spot where units stop
at the gate. A pour hits everyone within reach, so a crowd waiting at the
gate is boiled together. Rams break it with few footmen in the way; rams
are limited to 4 (9 alone would win), so they need tough company: 4 rams, 5 shieldbearers and
6 footmen win, and so do 4 rams with 8 shieldbearers. Crowds (4 rams then 16 footmen; 3 rams, 5
shieldbearers and 9 footmen, since the taunt doesn't stop oil) lose; with
archer towers in the same places, both win. Sappers and catapults aren't offered: cauldrons
are short-ranged and beside the road, so either beats them easily, which
would teach nothing about the cauldron. (Phase 11: the keep went from 60
to 30 HP when the ram's keep damage went from 40 to 10. Phase 12: to 45, more
than 4 rams can take even if all survive, with 40 more budget, so that
trained rams alone lose.)
-}
boilingOil : Level
boilingOil =
    Level.builtIn
        { name = "Boiling Oil"
        , briefing = "A gate bars the road under four cauldrons, which pour on everyone near them at once. Whoever crowds at the gate is boiled together."
        , units = ( Footman, [ Ram, Scout, Shieldbearer ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( Lane.fromDefinition { name = "Gated", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 45
        , budget = 280
        , towers =
            [ { tile = { column = 6, row = 3 }, kind = Cauldron, rank = RankOne }
            , { tile = { column = 6, row = 5 }, kind = Cauldron, rank = RankOne }
            , { tile = { column = 7, row = 3 }, kind = Cauldron, rank = RankOne }
            , { tile = { column = 7, row = 5 }, kind = Cauldron, rank = RankOne }
            ]
        , gates = [ { tile = { column = 7, row = 4 }, hp = 300 } ]
        , holdLimit = Ticks.fromInt (30 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = { noLimits | ram = Just 4 }
        , waves = []
        , commands = [ Rally ]
        , goals = { budgetLeft = 40, survivors = 8 }
        }


{-| Level 12, the tar pit's level. One road with five tiles of tar in the
middle, between four archer towers that stand beside it, the last two of
rank II (the first towers of the campaign above rank I). Units on tar walk
at half speed, so anything that walks through spends twice as long under
the arrows. Sappers stand still to work anyway, so the answer is to bring
the towers down first: 4 sappers then 10 footmen win. One sapper too few is
what the tar punishes: 1 sapper with 12 scouts and 11 footmen lose here and
win once the tar is taken away. Rams aren't offered: they won by toughness
alone. Each limit stops an army that won without a sapper
(`SpamTest.forbidden` lists them, for this level and all after it).
-}
tarRoad : Level
tarRoad =
    Level.builtIn
        { name = "Tar Road"
        , briefing = "Tar slows everyone to half speed, right under the archers: walking through takes twice the arrows. Gold studs mark towers built up to rank II: tougher, and quicker to fire."
        , units = ( Footman, [ Scout, Shieldbearer, Sapper, Catapult ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( Lane.fromDefinition { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 70
        , budget = 200
        , towers =
            [ { tile = { column = 5, row = 3 }, kind = Archer, rank = RankOne }
            , { tile = { column = 6, row = 5 }, kind = Archer, rank = RankOne }
            , { tile = { column = 8, row = 3 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 9, row = 5 }, kind = Archer, rank = RankTwo }
            ]
        , gates = []
        , holdLimit = Ticks.fromInt (30 * 60)
        , gateRepair = StaysBroken
        , tarPits = [ { column = 5, row = 4 }, { column = 6, row = 4 }, { column = 7, row = 4 }, { column = 8, row = 4 }, { column = 9, row = 4 } ]
        , unitLimits = { noLimits | footman = Just 17, scout = Just 25, catapult = Just 2 }
        , waves = []
        , commands = [ Rally ]
        , goals = { budgetLeft = 30, survivors = 11 }
        }


{-| Level 13, the lookout tower's level. One road. A lookout tower stands
beside it, the first tower a sapper meets, with three archer towers within
its 2 m, and one more archer near the keep. While the lookout stands, the
three near it fire 25% faster. Sappers sent first tear the lookout down
before anything else, and the archers slow to their usual pace: 3 sappers
then 12 footmen win. 6 shieldbearers leading 8 footmen, which win without
the lookout, lose with it. Rams aren't offered: they won by toughness alone
on every layout tried.
-}
lookout : Level
lookout =
    Level.builtIn
        { name = "The Lookout"
        , briefing = "A lookout spots for the archers around it: they shoot 25% faster while it stands."
        , units = ( Footman, [ Scout, Shieldbearer, Sapper, Catapult ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( Lane.fromDefinition { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 80
        , budget = 200
        , towers =
            [ { tile = { column = 5, row = 5 }, kind = Lookout, rank = RankOne }
            , { tile = { column = 4, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 6, row = 6 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 7, row = 5 }, kind = Archer, rank = RankOne }
            , { tile = { column = 11, row = 3 }, kind = Archer, rank = RankOne }
            ]
        , gates = []
        , holdLimit = Ticks.fromInt (30 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = { noLimits | footman = Just 14, shieldbearer = Just 6, catapult = Just 2 }
        , waves = []
        , commands = [ Rally ]
        , goals = { budgetLeft = 45, survivors = 12 }
        }


{-| Level 14, the war priest's level. One road, with seven archer towers
beside it (all but two of rank II), alternating sides, each covering its own
stretch, so anyone walking the road is shot all the way along it.
Shieldbearers draw every arrow, but alone they wear down before the keep. A
priest walking right behind each shieldbearer heals it (6 HP a second,
within 1 m) and the column holds: 1 shieldbearer, then 3 shieldbearer-priest
pairs, then 7 footmen win. The same column with each priest swapped for
another shieldbearer loses, and so do the priests in a block behind the
shieldbearers (out of reach of most of them), footmen alone and
shieldbearers alone. Rams aren't offered.
-}
gauntlet : Level
gauntlet =
    Level.builtIn
        { name = "The Gauntlet"
        , briefing = "Seven archers line the road and wear down anyone who walks it, one arrow at a time."
        , units = ( Footman, [ Shieldbearer, Priest ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( Lane.fromDefinition { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 60
        , budget = 240
        , towers =
            [ { tile = { column = 2, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 4, row = 2 }, kind = Archer, rank = RankOne }
            , { tile = { column = 6, row = 6 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 8, row = 2 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 10, row = 6 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 12, row = 2 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 13, row = 6 }, kind = Archer, rank = RankTwo }
            ]
        , gates = []
        , holdLimit = Ticks.fromInt (30 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = { noLimits | shieldbearer = Just 6 }
        , waves = []
        , commands = [ Rally ]
        , goals = { budgetLeft = 50, survivors = 9 }
        }


{-| Level 15, the first with waves. One road. In wave 1, four archer
towers stand beside it, where sappers can reach them; the keep has 120
HP, more than wave 1's budget (160) can take down. Before wave 2 the
defender raises three more archers set back from the road, out of a
sapper's reach, and the player gets 120 more. Sappers sent first in wave
1 leave the road's towers rubble (rubble stays), and shieldbearers lead
wave 2 past the new towers: 4 sappers and 6 footmen, then 3 shieldbearers
and 6 footmen win. Sending everything in one wave loses either way, so
does footmen in wave 1, and wave-2 armies that win without the new
towers (12 footmen, or catapults) lose with them.
-}
reinforcements : Level
reinforcements =
    Level.builtIn
        { name = "Reinforcements"
        , briefing = "Two waves. An untrained army can't take the keep on wave 1's budget. Before wave 2 the defender raises three more archers back from the road, and you get 120 more to spend."
        , units = ( Footman, [ Shieldbearer, Sapper, Catapult ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( Lane.fromDefinition { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 120
        , budget = 160
        , towers =
            [ { tile = { column = 3, row = 5 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 5, row = 3 }, kind = Archer, rank = RankOne }
            , { tile = { column = 7, row = 5 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 9, row = 3 }, kind = Archer, rank = RankTwo }
            ]
        , gates = []
        , holdLimit = Ticks.fromInt (30 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = { noLimits | catapult = Just 3 }
        , waves =
            [ { budget = 120
              , towers =
                    [ { tile = { column = 11, row = 6 }, kind = Archer, rank = RankTwo }
                    , { tile = { column = 11, row = 2 }, kind = Archer, rank = RankTwo }
                    , { tile = { column = 7, row = 2 }, kind = Archer, rank = RankTwo }
                    ]
              , reserve = []
              }
            ]
        , commands = [ Rally ]
        , goals = { budgetLeft = 40, survivors = 15 }
        }


{-| Level 16, the first with a cannon. It stands where the road's long
straight ends, so its ball flies back down the whole column: 16 footmen and
16 scouts, who win without it, lose. Sappers sent first clear the two archers on the way and
then the cannon (3, then 17 footmen). Six shieldbearers in front soak the
balls instead, and so do shieldbearers with priests between them
(`CombinationTest`).
-}
downTheBarrel : Level
downTheBarrel =
    Level.builtIn
        { name = "Down the Barrel"
        , briefing = "A long straight road, and a cannon at the end of it. Its ball goes through everyone in line."
        , units = ( Footman, [ Ram, Scout, Shieldbearer, Sapper, Priest ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( Lane.fromDefinition { name = "Road", start = { column = 0, row = 6 }, legs = [ ( East, 10 ), ( South, 3 ), ( East, 3 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 2 }, northEast = { column = 14, row = 4 } }
        , keepHp = 80
        , budget = 250
        , towers =
            [ { tile = { column = 4, row = 7 }, kind = Archer, rank = RankOne }
            , { tile = { column = 11, row = 6 }, kind = Cannon, rank = RankOne }
            , { tile = { column = 8, row = 7 }, kind = Archer, rank = RankOne }
            , { tile = { column = 9, row = 4 }, kind = Archer, rank = RankOne }
            ]
        , gates = []
        , holdLimit = Ticks.fromInt (30 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = { noLimits | footman = Just 16, shieldbearer = Just 6 }
        , waves = []
        , commands = [ Rally ]
        , goals = { budgetLeft = 40, survivors = 14 }
        }


{-| Level 17, the first with a mortar. It stands out of a sapper's reach
and drops shells on the gate, where an army must stop. The answer is to stop
there as briefly as possible: 5 rams and 12 footmen win where 4 rams and 15
footmen, at the same price, don't. Or catapults, which break the gate from
down the road; they are limited to 3 because 5 won alone.
The keep has 90 HP because 9 trained rams alone won against 80 (`SpamTest`).
-}
fallingFire : Level
fallingFire =
    Level.builtIn
        { name = "Falling Fire"
        , briefing = "A mortar has the range of the gate, and its shells burst wide. Whoever stands there long is under fire."
        , units = ( Footman, [ Ram, Scout, Shieldbearer, Catapult ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( Lane.fromDefinition { name = "Gated", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 90
        , budget = 270
        , towers =
            [ { tile = { column = 9, row = 8 }, kind = Mortar, rank = RankOne }
            , { tile = { column = 4, row = 2 }, kind = Archer, rank = RankOne }
            , { tile = { column = 6, row = 6 }, kind = Archer, rank = RankOne }
            , { tile = { column = 11, row = 2 }, kind = Archer, rank = RankOne }
            ]
        , gates = [ { tile = { column = 8, row = 4 }, hp = 240 } ]
        , holdLimit = Ticks.fromInt (30 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = { noLimits | shieldbearer = Just 6, catapult = Just 3 }
        , waves = []
        , commands = [ Rally ]
        , goals = { budgetLeft = 40, survivors = 10 }
        }


{-| Level 18, the first with a storm spire. On a straight road,
units marching in line are too far apart for its spark to jump, but tar slows
them until they bunch up, and the spire stands over the tar. This is a level that asks for sappers: 2 of
them behind which 6 shieldbearers or 2 priests lead the rest, or 5 alone in
front.
-}
theStorm : Level
theStorm =
    Level.builtIn
        { name = "The Storm"
        , briefing = "Lightning leaps from one to the next wherever a column bunches up, and the tar sees to that."
        , units = ( Footman, [ Ram, Scout, Shieldbearer, Sapper, Priest ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( Lane.fromDefinition { name = "Road", start = { column = 0, row = 4 }, legs = [ ( East, 13 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 3 }, northEast = { column = 14, row = 5 } }
        , keepHp = 80
        , budget = 250
        , towers =
            [ { tile = { column = 3, row = 5 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 6, row = 5 }, kind = Spire, rank = RankOne }
            , { tile = { column = 8, row = 3 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 9, row = 5 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 11, row = 6 }, kind = Archer, rank = RankTwo }
            ]
        , gates = []
        , holdLimit = Ticks.fromInt (30 * 60)
        , gateRepair = StaysBroken
        , tarPits = [ { column = 6, row = 4 }, { column = 7, row = 4 }, { column = 8, row = 4 } ]
        , unitLimits = noLimits
        , waves = []
        , commands = [ Rally ]
        , goals = { budgetLeft = 60, survivors = 13 }
        }


{-| Level 19, where the new towers guard each other, and where marking a
tower wins. The cannon looks down the straight and a spire waits round the
bend. Sappers could bring the cannon down, but a sniper out of their reach
shoots them first, and four empty lookouts beside the road make them stop on
the way. So: shieldbearers in front to draw the sniper, and the cannon marked,
so the sappers walk past the lookouts. 3 shieldbearers, 3 sappers and 14
footmen win every time with it marked and never without. Catapults behind
shieldbearers, or priests, win without any sapper. Catapults are limited to
3: six won alone.
-}
marksman : Level
marksman =
    Level.builtIn
        { name = "The Marksman"
        , briefing = "A sniper picks off your specialists before they reach the cannon. The lookouts on the way are only decoys."
        , units = ( Footman, [ Ram, Scout, Shieldbearer, Sapper, Catapult, Priest ] )
        , size = { columns = 15, rows = 9 }
        , lanes = ( Lane.fromDefinition { name = "Road", start = { column = 0, row = 6 }, legs = [ ( East, 10 ), ( South, 3 ), ( East, 3 ) ] }, [] )
        , keep = { southWest = { column = 14, row = 2 }, northEast = { column = 14, row = 4 } }
        , keepHp = 80
        , budget = 280
        , towers =
            [ { tile = { column = 2, row = 7 }, kind = Lookout, rank = RankOne }
            , { tile = { column = 4, row = 5 }, kind = Lookout, rank = RankOne }
            , { tile = { column = 6, row = 7 }, kind = Lookout, rank = RankOne }
            , { tile = { column = 11, row = 6 }, kind = Cannon, rank = RankOne }
            , { tile = { column = 7, row = 3 }, kind = Sniper, rank = RankOne }
            , { tile = { column = 8, row = 5 }, kind = Lookout, rank = RankOne }
            , { tile = { column = 8, row = 8 }, kind = Archer, rank = RankOne }
            , { tile = { column = 12, row = 5 }, kind = Spire, rank = RankOne }
            ]
        , gates = []
        , holdLimit = Ticks.fromInt (30 * 60)
        , gateRepair = StaysBroken
        , tarPits = []
        , unitLimits = { noLimits | footman = Just 18, scout = Just 20, shieldbearer = Just 6, catapult = Just 3 }
        , waves = []
        , commands = [ Rally ]
        , goals = { budgetLeft = 20, survivors = 10 }
        }


{-| Level 20, the first exam level, and the first with a way in from the
north and with roads that cross. It teaches nothing new, but its towers work
together, a different pair on each road. The West road is short, barred by a
300 HP gate beside a cauldron, with a mortar trained on the queue in front
of the gate: 3 sappers fell the cauldron and 20 footmen come through before
the mortar can thin them. The North road has no gate, but goes the long way
round over tar, and a spire chains through whoever the tar bunches up. No
untrained army found wins there; trained ones do. Take the mortar, or the
spire, away and armies that never win on its road nearly always do
(`CombinationTest`).

The gate is rebuilt 15 s after it falls, so waiting costs something here.
The mortar hides that by beating the slow gate-breakers, so `ParArmyTest`
shows it with the mortar gone.

-}
crossroads : Level
crossroads =
    Level.builtIn
        { name = "Crossroads"
        , briefing = "West: a gate they rebuild, with oil beside it and a mortar for whoever waits there. North: tar, and lightning over it."
        , units = ( Footman, [ Ram, Scout, Shieldbearer, Sapper, Catapult, Priest ] )
        , size = { columns = 15, rows = 9 }
        , lanes =
            ( Lane.fromDefinition { name = "West", start = { column = 0, row = 4 }, legs = [ ( East, 11 ) ] }
            , [ Lane.fromDefinition { name = "North", start = { column = 5, row = 8 }, legs = [ ( South, 6 ), ( East, 7 ) ] } ]
            )
        , keep = { southWest = { column = 12, row = 3 }, northEast = { column = 12, row = 5 } }
        , keepHp = 120
        , budget = 280
        , towers =
            [ { tile = { column = 6, row = 6 }, kind = Ballista, rank = RankTwo }
            , { tile = { column = 4, row = 2 }, kind = Mortar, rank = RankTwo }
            , { tile = { column = 7, row = 5 }, kind = Cauldron, rank = RankTwo }
            , { tile = { column = 8, row = 1 }, kind = Spire, rank = RankTwo }
            , { tile = { column = 10, row = 1 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 9, row = 1 }, kind = Lookout, rank = RankOne }
            ]
        , gates = [ { tile = { column = 8, row = 4 }, hp = 300 } ]
        , holdLimit = Ticks.fromInt (45 * 60)
        , gateRepair = RebuiltAfter (Ticks.fromInt (15 * 60))
        , tarPits = [ { column = 8, row = 2 }, { column = 9, row = 2 }, { column = 10, row = 2 } ]
        , unitLimits = { noLimits | catapult = Just 2 }
        , waves = []
        , commands = [ Rally ]
        , goals = { budgetLeft = 50, survivors = 20 }
        }


{-| Level 21, the first where the defender responds. The keep stands in the
middle with a road from each side, so towers beside one road do little for
the other. Wave 1 meets two archers a road, and a gate on the West one.
Before wave 2 both roads get ballistas, and the reserve goes up beside the
road that saw the most units: a cannon, a spire, a cauldron and an archer,
all rank III.

So the road that worked is the wrong one to use again: 3 sappers and 9
footmen down East, then 7 shieldbearers, 3 priests and 7 footmen, win if
wave 2 takes the West road and lose if it takes the East again. The other
way round works too, and so does a feint: scouts down one road while the
real attack takes the other. `ParArmyTest` plays them all.

Saving everything for wave 2 behind a scout or two loses, because the
reserve then covers both roads (`fewestToRead`). Each limit stops an army
that won whatever the defender did.

-}
theReserve : Level
theReserve =
    Level.builtIn
        { name = "The Reserve"
        , briefing = "Two roads, lightly held at first. Before wave 2 come ballistas, and a strong reserve beside the road you used most: a cannon, lightning and oil. You get 300 more to spend."
        , units = ( Footman, [ Ram, Scout, Shieldbearer, Sapper, Catapult, Priest ] )
        , size = { columns = 15, rows = 9 }
        , lanes =
            ( Lane.fromDefinition { name = "West", start = { column = 0, row = 6 }, legs = [ ( East, 3 ), ( South, 4 ), ( East, 3 ), ( North, 2 ) ] }
            , [ Lane.fromDefinition { name = "East", start = { column = 14, row = 2 }, legs = [ ( West, 3 ), ( North, 4 ), ( West, 3 ), ( South, 2 ) ] } ]
            )
        , keep = { southWest = { column = 7, row = 3 }, northEast = { column = 7, row = 5 } }
        , keepHp = 185
        , budget = 170
        , towers =
            [ { tile = { column = 2, row = 4 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 2, row = 2 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 12, row = 4 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 10, row = 7 }, kind = Archer, rank = RankTwo }
            ]
        , gates = [ { tile = { column = 3, row = 4 }, hp = 300 } ]
        , holdLimit = Ticks.fromInt (45 * 60)
        , gateRepair = StaysBroken
        , tarPits = [ { column = 10, row = 6 }, { column = 9, row = 6 } ]
        , unitLimits = { noLimits | footman = Just 18, scout = Just 10, priest = Just 3 }
        , waves =
            [ { budget = 300
              , towers =
                    [ { tile = { column = 1, row = 4 }, kind = Ballista, rank = RankTwo }
                    , { tile = { column = 2, row = 1 }, kind = Ballista, rank = RankTwo }
                    , { tile = { column = 13, row = 4 }, kind = Ballista, rank = RankTwo }
                    , { tile = { column = 12, row = 7 }, kind = Ballista, rank = RankTwo }
                    , { tile = { column = 10, row = 4 }, kind = Cauldron, rank = RankTwo }
                    ]
              , reserve =
                    [ { kind = Cannon, rank = RankThree, tiles = [ ( "West", { column = 7, row = 2 } ), ( "East", { column = 7, row = 6 } ) ] }
                    , { kind = Spire, rank = RankThree, tiles = [ ( "West", { column = 5, row = 3 } ), ( "East", { column = 9, row = 5 } ) ] }
                    , { kind = Cauldron, rank = RankThree, tiles = [ ( "West", { column = 5, row = 1 } ), ( "East", { column = 9, row = 7 } ) ] }
                    , { kind = Archer, rank = RankThree, tiles = [ ( "West", { column = 6, row = 1 } ), ( "East", { column = 8, row = 7 } ) ] }
                    ]
              }
            ]
        , commands = [ Rally ]
        , goals = { budgetLeft = 55, survivors = 22 }
        }


{-| Level 22. Two roads, each driven by a lookout that stands beside it. The
South road runs over tar under two archers, a ballista and a spire that
chains through whoever the tar bunches up: sappers fell the lookout, then
catapults and footmen follow. The East road has a gate with a cannon beside
it that hits the crowd waiting there; trained priests or rams get an army
through. `CombinationTest` plays armies for both roads, and shows each is
much easier without its spire or its cannon; `ParArmyTest` shows the
lookouts matter too. Catapults are limited to 2, since 4 with footmen walked
down either road.
-}
watch : Level
watch =
    Level.builtIn
        { name = "The Watch"
        , briefing = "A lookout drives the towers on each road. South: tar, with lightning over it. East: a gate, then a straight run at a cannon."
        , units = ( Footman, [ Ram, Scout, Shieldbearer, Sapper, Catapult, Priest ] )
        , size = { columns = 15, rows = 9 }
        , lanes =
            ( Lane.fromDefinition { name = "South", start = { column = 3, row = 0 }, legs = [ ( North, 3 ), ( East, 4 ), ( North, 3 ) ] }
            , [ Lane.fromDefinition { name = "East", start = { column = 14, row = 1 }, legs = [ ( West, 3 ), ( North, 6 ), ( West, 2 ) ] } ]
            )
        , keep = { southWest = { column = 6, row = 7 }, northEast = { column = 8, row = 7 } }
        , keepHp = 120
        , budget = 280
        , towers =
            [ { tile = { column = 4, row = 2 }, kind = Lookout, rank = RankOne }
            , { tile = { column = 4, row = 4 }, kind = Archer, rank = RankOne }
            , { tile = { column = 5, row = 2 }, kind = Archer, rank = RankOne }
            , { tile = { column = 8, row = 4 }, kind = Ballista, rank = RankTwo }
            , { tile = { column = 10, row = 3 }, kind = Lookout, rank = RankOne }
            , { tile = { column = 10, row = 4 }, kind = Archer, rank = RankOne }
            , { tile = { column = 12, row = 3 }, kind = Archer, rank = RankOne }
            , { tile = { column = 11, row = 8 }, kind = Cannon, rank = RankTwo }
            , { tile = { column = 6, row = 2 }, kind = Spire, rank = RankTwo }
            ]
        , gates = [ { tile = { column = 11, row = 4 }, hp = 200 } ]
        , holdLimit = Ticks.fromInt (45 * 60)
        , gateRepair = StaysBroken
        , tarPits = [ { column = 6, row = 3 }, { column = 7, row = 3 }, { column = 7, row = 4 } ]
        , unitLimits = { noLimits | catapult = Just 2 }
        , waves = []
        , commands = [ Rally ]
        , goals = { budgetLeft = 60, survivors = 22 }
        }


{-| Level 23, the last: three roads from three edges, two waves, and a
reserve that can answer only one road. A mortar, a spire and a cannon each
cover a road from wave 1 on. Before wave 2 an archer, a sniper and a
cauldron go up, and the reserve (three cauldrons and a spire, rank III)
beside the road used most. So the player picks two roads and an army for
each: five of the six ways to turn have winning armies, in different mixes.
Using one road twice is much harder; only trained sappers in the East were
found to manage it. Saving everything for wave 2 behind one scout loses.
-}
lastKeep : Level
lastKeep =
    Level.builtIn
        { name = "The Last Keep"
        , briefing = "West: a gate under a mortar. South: tar under lightning. East: a cannon and its lookout. Wave 2 adds a sniper, a reserve beside your busiest road, and 340 more to spend."
        , units = ( Footman, [ Ram, Scout, Shieldbearer, Sapper, Catapult, Priest ] )
        , size = { columns = 15, rows = 9 }
        , lanes =
            ( Lane.fromDefinition { name = "West", start = { column = 0, row = 6 }, legs = [ ( East, 3 ), ( South, 2 ), ( East, 3 ) ] }
            , [ Lane.fromDefinition { name = "South", start = { column = 3, row = 0 }, legs = [ ( North, 1 ), ( East, 4 ), ( North, 2 ) ] }
              , Lane.fromDefinition { name = "East", start = { column = 14, row = 2 }, legs = [ ( West, 3 ), ( North, 3 ), ( West, 3 ) ] }
              ]
            )
        , keep = { southWest = { column = 7, row = 4 }, northEast = { column = 7, row = 6 } }
        , keepHp = 170
        , budget = 180
        , towers =
            [ { tile = { column = 4, row = 5 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 2, row = 4 }, kind = Mortar, rank = RankThree }
            , { tile = { column = 6, row = 0 }, kind = Spire, rank = RankTwo }
            , { tile = { column = 5, row = 2 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 8, row = 2 }, kind = Archer, rank = RankTwo }
            , { tile = { column = 11, row = 6 }, kind = Cannon, rank = RankThree }
            , { tile = { column = 12, row = 5 }, kind = Lookout, rank = RankOne }
            , { tile = { column = 9, row = 6 }, kind = Archer, rank = RankTwo }
            ]
        , gates = [ { tile = { column = 3, row = 5 }, hp = 300 } ]
        , holdLimit = Ticks.fromInt (45 * 60)
        , gateRepair = StaysBroken
        , tarPits = [ { column = 5, row = 1 }, { column = 6, row = 1 } ]
        , unitLimits = { noLimits | catapult = Just 2 }
        , waves =
            [ { budget = 340
              , towers =
                    [ { tile = { column = 5, row = 3 }, kind = Archer, rank = RankTwo }
                    , { tile = { column = 9, row = 7 }, kind = Sniper, rank = RankThree }
                    , { tile = { column = 10, row = 6 }, kind = Cauldron, rank = RankTwo }
                    ]
              , reserve =
                    [ { kind = Cauldron, rank = RankThree, tiles = [ ( "West", { column = 2, row = 7 } ), ( "South", { column = 5, row = 0 } ), ( "East", { column = 12, row = 3 } ) ] }
                    , { kind = Spire, rank = RankThree, tiles = [ ( "West", { column = 6, row = 5 } ), ( "South", { column = 6, row = 2 } ), ( "East", { column = 9, row = 4 } ) ] }
                    , { kind = Cauldron, rank = RankThree, tiles = [ ( "West", { column = 5, row = 5 } ), ( "South", { column = 8, row = 3 } ), ( "East", { column = 10, row = 4 } ) ] }
                    , { kind = Cauldron, rank = RankThree, tiles = [ ( "West", { column = 2, row = 5 } ), ( "South", { column = 8, row = 1 } ), ( "East", { column = 8, row = 6 } ) ] }
                    ]
              }
            ]
        , commands = [ Rally ]
        , goals = { budgetLeft = 80, survivors = 28 }
        }
