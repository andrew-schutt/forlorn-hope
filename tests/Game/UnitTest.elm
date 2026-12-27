module Game.UnitTest exposing (suite)

{-| Each unit kind has a role, and its numbers must fit it. These tests pin
the relationships the roles depend on, not exact numbers, so the balance
tool can still tune them.
-}

import Expect
import Game.Ticks as Ticks
import Game.Unit as Unit exposing (Ability(..), UnitKind(..))
import Length
import Speed
import Test exposing (Test)


suite : Test
suite =
    Test.describe "unit roles"
        [ Test.describe "the scout is a cheap, fast, fragile decoy"
            [ Test.test "it is cheaper than every other unit" <|
                \_ ->
                    others Scout
                        |> List.filter (\kind -> (Unit.stats kind).cost <= (Unit.stats Scout).cost)
                        |> Expect.equal []
            , Test.test "it is faster than every other unit" <|
                \_ ->
                    others Scout
                        |> List.filter (\kind -> metersPerSecond kind >= metersPerSecond Scout)
                        |> Expect.equal []
            , Test.test "it has less HP than every other unit" <|
                \_ ->
                    others Scout
                        |> List.filter (\kind -> (Unit.stats kind).maxHp <= (Unit.stats Scout).maxHp)
                        |> Expect.equal []
            ]
        , Test.describe "the shieldbearer is a protector: tougher than a footman, cheaper than a ram"
            [ Test.test "it has more HP than a footman" <|
                \_ ->
                    (Unit.stats Shieldbearer).maxHp
                        |> Expect.greaterThan (Unit.stats Footman).maxHp
            , Test.test "it is cheaper than a ram" <|
                \_ ->
                    (Unit.stats Shieldbearer).cost
                        |> Expect.lessThan (Unit.stats Ram).cost
            ]
        , Test.describe "the ram is a gate breaker (Phase 11): necessary at a gate, poor at the keep"
            [ Test.test "per coin, it does more gate damage than any other unit" <|
                \_ ->
                    others Ram
                        |> List.filter (\kind -> perCoin .gateDamage kind >= perCoin .gateDamage Ram)
                        |> Expect.equal []
            , Test.test "per coin, it does less keep damage than a footman, and less than half as much" <|
                \_ ->
                    (perCoin .keepDamage Ram * 2)
                        |> Expect.lessThan (perCoin .keepDamage Footman)
            ]
        , Test.test "each kind's special ability is data on its stats: the shieldbearer taunts, the sapper saps, the catapult shells, the priest heals" <|
            \_ ->
                Unit.all
                    |> List.map (\kind -> ( kind, abilityName (Unit.stats kind).ability ))
                    |> Expect.equal
                        [ ( Footman, "none" )
                        , ( Ram, "none" )
                        , ( Scout, "none" )
                        , ( Shieldbearer, "taunt" )
                        , ( Sapper, "sap" )
                        , ( Catapult, "shell" )
                        , ( Priest, "heal" )
                        ]
        , Test.test "Unit.all lists every kind once, by following Unit.after from the footman to the last kind" <|
            \_ ->
                ( Unit.all
                , List.map Unit.after Unit.all
                )
                    |> Expect.equal
                        ( [ Footman, Ram, Scout, Shieldbearer, Sapper, Catapult, Priest ]
                        , List.map Just (List.drop 1 Unit.all) ++ [ Nothing ]
                        )
        , Test.test "every unit has a one-line description for the HUD" <|
            \_ ->
                Unit.all
                    |> List.filter
                        (\kind ->
                            let
                                description : String
                                description =
                                    (Unit.stats kind).description
                            in
                            String.isEmpty (String.trim description) || String.contains "\n" description
                        )
                    |> Expect.equal []
        , Test.test "the war priest's description gives its real reach and healing" <|
            \_ ->
                case (Unit.stats Priest).ability of
                    Heal heal ->
                        [ "within " ++ String.fromFloat (Length.inMeters heal.range) ++ " m"
                        , String.fromInt (heal.amount * 60 // Ticks.toInt heal.cooldownTicks) ++ " HP a second"
                        ]
                            |> List.filter (\words -> not (String.contains words (Unit.describe (Unit.stats Priest))))
                            |> Expect.equal []

                    _ ->
                        Expect.fail "the war priest doesn't heal"
        ]


others : UnitKind -> List UnitKind
others kind =
    List.filter (\other -> other /= kind) Unit.all


metersPerSecond : UnitKind -> Float
metersPerSecond kind =
    Speed.inMetersPerSecond (Unit.stats kind).speed


abilityName : Ability -> String
abilityName ability =
    case ability of
        NoAbility ->
            "none"

        Taunt ->
            "taunt"

        Sap _ ->
            "sap"

        Shell _ ->
            "shell"

        Heal _ ->
            "heal"


perCoin : (Unit.Stats -> Int) -> UnitKind -> Float
perCoin field kind =
    toFloat (field (Unit.stats kind)) / toFloat (Unit.stats kind).cost
