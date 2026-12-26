module Game.HpTest exposing (suite)

import Expect
import Fuzz
import Game.Hp as Hp
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Hp: HP that can't leave 0 to its maximum"
        [ Test.test "full HP is the maximum, and a maximum below 1 becomes 1" <|
            \_ ->
                [ Hp.full 30, Hp.full 0, Hp.full -5 ]
                    |> List.map (\hp -> ( Hp.left hp, Hp.most hp ))
                    |> Expect.equal [ ( 30, 30 ), ( 1, 1 ), ( 1, 1 ) ]
        , Test.test "upTo keeps the HP given between 0 and the maximum" <|
            \_ ->
                [ Hp.upTo 30 12, Hp.upTo 30 45, Hp.upTo 30 -3, Hp.upTo 0 5 ]
                    |> List.map (\hp -> ( Hp.left hp, Hp.most hp ))
                    |> Expect.equal [ ( 12, 30 ), ( 30, 30 ), ( 0, 30 ), ( 1, 1 ) ]
        , Test.test "damage takes HP away and stops at 0; healing adds it and stops at the maximum" <|
            \_ ->
                ( ( Hp.full 30 |> Hp.damage 12 |> Hp.left, Hp.full 30 |> Hp.damage 50 |> Hp.left )
                , ( Hp.upTo 30 10 |> Hp.heal 6 |> Hp.left, Hp.upTo 30 28 |> Hp.heal 6 |> Hp.left )
                )
                    |> Expect.equal ( ( 18, 0 ), ( 16, 30 ) )
        , Test.test "negative damage heals nothing, and negative healing does no damage" <|
            \_ ->
                ( Hp.upTo 30 10 |> Hp.damage -5 |> Hp.left, Hp.upTo 30 10 |> Hp.heal -5 |> Hp.left )
                    |> Expect.equal ( 10, 10 )
        , Test.test "isEmpty at 0 HP only; isFull at the maximum only" <|
            \_ ->
                [ Hp.upTo 30 0, Hp.upTo 30 1, Hp.full 30 ]
                    |> List.map (\hp -> ( Hp.isEmpty hp, Hp.isFull hp ))
                    |> Expect.equal [ ( True, False ), ( False, False ), ( False, True ) ]
        , Test.test "fraction is the share of the maximum left" <|
            \_ ->
                [ Hp.upTo 40 10, Hp.full 40, Hp.upTo 40 0 ]
                    |> List.map Hp.fraction
                    |> Expect.equal [ 0.25, 1, 0 ]
        , Test.fuzz (Fuzz.listOfLengthBetween 0 20 (Fuzz.pair Fuzz.bool (Fuzz.intRange -50 200))) "any damage and healing leaves HP between 0 and the maximum" <|
            \changes ->
                changes
                    |> List.foldl
                        (\( isDamage, amount ) hp ->
                            if isDamage then
                                Hp.damage amount hp

                            else
                                Hp.heal amount hp
                        )
                        (Hp.full 120)
                    |> (\hp -> ( Hp.left hp >= 0 && Hp.left hp <= 120, Hp.most hp ))
                    |> Expect.equal ( True, 120 )
        ]
