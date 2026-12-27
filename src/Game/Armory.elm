module Game.Armory exposing (Change(..), Choice(..), Step(..), Training(..), Upgrade, Upgrades, choose, cost, describe, price, stats, training, undo, untrained, upgrade, withTraining)

{-| What the player's army has been trained in: up to two steps per unit
kind, each a choice of one of two upgrades. It says what every upgrade does
and costs, and gives a unit's numbers with its upgrades counted (`stats`).
Who may buy what, and with how much renown, is `Game.Campaign`'s to say.

An upgrade never changes what a unit costs, so the budget buys the same
army whatever it is trained in.

-}

import Game.Clock as Clock
import Game.Ticks as Ticks
import Game.Unit as Unit exposing (UnitKind(..))
import Length
import Quantity
import Speed



-- WHAT THE ARMY HAS


{-| The training of every unit kind. A field per kind, so a new kind is a
compile error in `training` and `withTraining` until it has one.
-}
type Upgrades
    = Upgrades
        { footman : Training
        , ram : Training
        , scout : Training
        , shieldbearer : Training
        , sapper : Training
        , catapult : Training
        , priest : Training
        }


{-| How far a kind is trained, and what was chosen at each step. The second
step can't be had without the first.
-}
type Training
    = Untrained
    | OneStep Choice
    | TwoSteps Choice Choice


{-| Which of a step's two upgrades: the one shown first, or the other.
-}
type Choice
    = Former
    | Latter


type Step
    = First
    | Second


{-| An army with no upgrades: every unit has the numbers in `Unit.stats`.
-}
untrained : Upgrades
untrained =
    Upgrades
        { footman = Untrained
        , ram = Untrained
        , scout = Untrained
        , shieldbearer = Untrained
        , sapper = Untrained
        , catapult = Untrained
        , priest = Untrained
        }


training : UnitKind -> Upgrades -> Training
training kind (Upgrades trained) =
    case kind of
        Footman ->
            trained.footman

        Ram ->
            trained.ram

        Scout ->
            trained.scout

        Shieldbearer ->
            trained.shieldbearer

        Sapper ->
            trained.sapper

        Catapult ->
            trained.catapult

        Priest ->
            trained.priest


withTraining : UnitKind -> Training -> Upgrades -> Upgrades
withTraining kind given (Upgrades trained) =
    Upgrades
        (case kind of
            Footman ->
                { trained | footman = given }

            Ram ->
                { trained | ram = given }

            Scout ->
                { trained | scout = given }

            Shieldbearer ->
                { trained | shieldbearer = given }

            Sapper ->
                { trained | sapper = given }

            Catapult ->
                { trained | catapult = given }

            Priest ->
                { trained | priest = given }
        )


{-| Choose an upgrade for a step, or swap the one chosen before. Choosing
the second step before the first changes nothing.
-}
choose : UnitKind -> Step -> Choice -> Upgrades -> Upgrades
choose kind step choice upgrades =
    withTraining kind
        (case ( step, training kind upgrades ) of
            ( First, Untrained ) ->
                OneStep choice

            ( First, OneStep _ ) ->
                OneStep choice

            ( First, TwoSteps _ second ) ->
                TwoSteps choice second

            ( Second, Untrained ) ->
                Untrained

            ( Second, OneStep first ) ->
                TwoSteps first choice

            ( Second, TwoSteps first _ ) ->
                TwoSteps first choice
        )
        upgrades


{-| Give a step up. Giving up the first gives up the second too.
-}
undo : UnitKind -> Step -> Upgrades -> Upgrades
undo kind step upgrades =
    withTraining kind
        (case ( step, training kind upgrades ) of
            ( First, _ ) ->
                Untrained

            ( Second, Untrained ) ->
                Untrained

            ( Second, OneStep first ) ->
                OneStep first

            ( Second, TwoSteps first _ ) ->
                OneStep first
        )
        upgrades



-- WHAT IT COSTS


{-| A step's price in renown, the same for every kind and choice. All
fourteen steps cost 56, one less than the 57 the nineteen levels can pay;
winning every level and reaching no other goal pays 19, enough for six
first steps.
-}
price : Step -> Int
price step =
    case step of
        First ->
            3

        Second ->
            5


{-| The renown all this training costs together.
-}
cost : Upgrades -> Int
cost upgrades =
    let
        ofKind : UnitKind -> Int
        ofKind kind =
            case training kind upgrades of
                Untrained ->
                    0

                OneStep _ ->
                    price First

                TwoSteps _ _ ->
                    price First + price Second
    in
    List.sum (List.map ofKind Unit.all)



-- WHAT IT DOES


{-| One upgrade: its name, and the one thing it changes.
-}
type alias Upgrade =
    { name : String
    , change : Change
    }


{-| What an upgrade adds to a unit's numbers. Speeds are in meters per
second and ranges in meters. The words the player reads come from this too
(`describe`), so an upgrade can't do anything but what it says.
-}
type Change
    = MoreHp Int
    | MoreSpeed Float
    | MoreKeepDamage Int
    | MoreGateDamage Int
    | FasterStrikes Int
    | MoreTowerDamage Int
    | MoreShellDamage Int
    | MoreShellRange Float
    | FasterReload Int
    | MoreHealing Int
    | MoreHealingRange Float


{-| The upgrade a choice stands for.
-}
upgrade : UnitKind -> Step -> Choice -> Upgrade
upgrade kind step choice =
    let
        options : ( Upgrade, Upgrade )
        options =
            case ( kind, step ) of
                ( Footman, First ) ->
                    ( Upgrade "Padded coats" (MoreHp 10), Upgrade "Light packs" (MoreSpeed 0.3) )

                ( Footman, Second ) ->
                    ( Upgrade "Sharp swords" (MoreKeepDamage 3), Upgrade "Crowbars" (MoreGateDamage 4) )

                ( Ram, First ) ->
                    ( Upgrade "Iron head" (MoreGateDamage 15), Upgrade "Covered roof" (MoreHp 20) )

                ( Ram, Second ) ->
                    ( Upgrade "Greased wheels" (MoreSpeed 0.2), Upgrade "Long ropes" (FasterStrikes 15) )

                ( Scout, First ) ->
                    ( Upgrade "Leather caps" (MoreHp 8), Upgrade "Torches" (MoreKeepDamage 2) )

                ( Scout, Second ) ->
                    ( Upgrade "Soft boots" (MoreSpeed 0.6), Upgrade "Grapples" (MoreGateDamage 3) )

                ( Shieldbearer, First ) ->
                    ( Upgrade "Tall shields" (MoreHp 25), Upgrade "Quick march" (MoreSpeed 0.3) )

                ( Shieldbearer, Second ) ->
                    ( Upgrade "Axes" (MoreGateDamage 7), Upgrade "Maces" (MoreKeepDamage 5) )

                ( Sapper, First ) ->
                    ( Upgrade "Steel picks" (MoreTowerDamage 10), Upgrade "Mail shirts" (MoreHp 25) )

                ( Sapper, Second ) ->
                    ( Upgrade "Light tools" (MoreSpeed 0.4), Upgrade "Powder kegs" (MoreKeepDamage 5) )

                ( Catapult, First ) ->
                    ( Upgrade "Heavy stones" (MoreShellDamage 10), Upgrade "Long arm" (MoreShellRange 0.75) )

                ( Catapult, Second ) ->
                    ( Upgrade "Drilled crew" (FasterReload 24), Upgrade "Side screens" (MoreHp 40) )

                ( Priest, First ) ->
                    ( Upgrade "Strong prayers" (MoreHealing 3), Upgrade "Loud prayers" (MoreHealingRange 0.5) )

                ( Priest, Second ) ->
                    ( Upgrade "Thick robes" (MoreHp 25), Upgrade "Walking staff" (MoreSpeed 0.3) )
    in
    case choice of
        Former ->
            Tuple.first options

        Latter ->
            Tuple.second options


{-| What an upgrade does, for the player.
-}
describe : Change -> String
describe change =
    case change of
        MoreHp more ->
            "+" ++ String.fromInt more ++ " HP"

        MoreSpeed more ->
            "+" ++ String.fromFloat more ++ " speed"

        MoreKeepDamage more ->
            "+" ++ String.fromInt more ++ " damage to the keep"

        MoreGateDamage more ->
            "+" ++ String.fromInt more ++ " damage to gates"

        FasterStrikes fewer ->
            "Strikes " ++ seconds fewer ++ " s sooner"

        MoreTowerDamage more ->
            "+" ++ String.fromInt more ++ " damage to towers"

        MoreShellDamage more ->
            "+" ++ String.fromInt more ++ " damage a shell"

        MoreShellRange more ->
            "Shells reach " ++ String.fromFloat more ++ " m further"

        FasterReload fewer ->
            "Shells come " ++ seconds fewer ++ " s sooner"

        MoreHealing more ->
            "Heals " ++ String.fromInt more ++ " HP more"

        MoreHealingRange more ->
            "Heals " ++ String.fromFloat more ++ " m further"


seconds : Int -> String
seconds ticks =
    String.fromFloat (toFloat (round (toFloat ticks * Clock.tickMs / 10)) / 100)


{-| A kind's numbers with its upgrades counted.
-}
stats : Upgrades -> UnitKind -> Unit.Stats
stats upgrades kind =
    let
        given : List Upgrade
        given =
            case training kind upgrades of
                Untrained ->
                    []

                OneStep first ->
                    [ upgrade kind First first ]

                TwoSteps first second ->
                    [ upgrade kind First first, upgrade kind Second second ]
    in
    List.foldl (\one -> apply one.change) (Unit.stats kind) given


apply : Change -> Unit.Stats -> Unit.Stats
apply change given =
    case change of
        MoreHp more ->
            { given | maxHp = given.maxHp + more }

        MoreSpeed more ->
            { given | speed = given.speed |> Quantity.plus (Speed.metersPerSecond more) }

        MoreKeepDamage more ->
            { given | keepDamage = given.keepDamage + more }

        MoreGateDamage more ->
            { given | gateDamage = given.gateDamage + more }

        FasterStrikes fewer ->
            { given | attackCooldownTicks = Ticks.fromInt (max 1 (Ticks.toInt given.attackCooldownTicks - fewer)) }

        MoreTowerDamage more ->
            { given | ability = Unit.mapSap (\sap -> { sap | towerDamage = sap.towerDamage + more }) given.ability }

        MoreShellDamage more ->
            { given | ability = Unit.mapShell (\shell -> { shell | damage = shell.damage + more }) given.ability }

        MoreShellRange more ->
            { given | ability = Unit.mapShell (\shell -> { shell | range = shell.range |> Quantity.plus (Length.meters more) }) given.ability }

        FasterReload fewer ->
            { given | ability = Unit.mapShell (\shell -> { shell | cooldownTicks = Ticks.fromInt (max 1 (Ticks.toInt shell.cooldownTicks - fewer)) }) given.ability }

        MoreHealing more ->
            { given | ability = Unit.mapHeal (\heal -> { heal | amount = heal.amount + more }) given.ability }

        MoreHealingRange more ->
            { given | ability = Unit.mapHeal (\heal -> { heal | range = heal.range |> Quantity.plus (Length.meters more) }) given.ability }
