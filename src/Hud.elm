module Hud exposing (Aim(..), Context, Messages, aimed, inAssault, title, view)

{-| The side panel beside the board while a level is played: the level's
name and briefing, the status line, budget and keep, the unit and deploy
buttons, the queue of orders not yet on the field, the commander's
abilities, the defenders, the assault controls,
and what the hovered tile holds. It has no game rules: it reads the game and sends `Messages`.
-}

import FrameReadout exposing (FrameReadout)
import Game exposing (Game, Outcome(..), Progress(..), Status(..))
import Game.Board exposing (Tile)
import Game.Campaign as Campaign exposing (Campaign)
import Game.Clock as Clock exposing (Clock)
import Game.Command as Command exposing (Command)
import Game.Hp as Hp
import Game.Level as Level exposing (Lane, Level)
import Game.Ticks as Ticks
import Game.Tower as Tower
import Game.Unit as Unit exposing (UnitKind)
import Html exposing (Html)
import Html.Attributes
import Html.Events
import Render.Layout as Layout
import Speed
import UnitChoice exposing (UnitChoice)


{-| What the panel's buttons send: one message for each thing the player
can ask for. `Main` fills it with its own `Msg`s.
-}
type alias Messages msg =
    { selectUnitType : UnitKind -> msg
    , deployToLane : Lane -> msg
    , startAssault : msg
    , pause : msg
    , resume : msg
    , changeSpeed : Clock.Speed -> msg
    , restart : msg
    , returnToLevelSelect : msg
    , chooseLevel : Level -> msg
    , toggleFrameTimeReadout : msg
    , aimCommand : Command -> msg
    , takeBackOrder : Int -> Game.Order -> msg
    }


{-| What the panel shows: the game, the clock that runs it, the unit the
deploy buttons send, the tile under the mouse, the campaign (for the next
level after a win), whether the dev-only frame-time button shows, the
frame-time readout, and where the panel sits (beside the board at a set
width, or below it at the window's full width).
-}
type alias Context =
    { game : Game
    , clock : Clock
    , unitChoice : UnitChoice
    , hoveredTile : Maybe Tile
    , campaign : Campaign
    , devControls : Bool
    , frameReadout : FrameReadout
    , aim : Aim
    , arrangement : Layout.Arrangement
    }


{-| Whether the player has picked a command and the next click on the
board says where to use it.
-}
type Aim
    = NotAiming
    | Aiming Command


{-| The aim that counts right now: a command picked but not usable (no
assault, no units on the field, too dear, or cooling down) counts as not aiming, so the board
goes back to sending units.
-}
aimed : Aim -> Game -> Aim
aimed aim game =
    case aim of
        Aiming command ->
            if Game.canCommand command game then
                aim

            else
                NotAiming

        NotAiming ->
            NotAiming


title : Html msg
title =
    Html.h1 [] [ Html.text "Forlorn Hope" ]


view : Messages msg -> Context -> Html msg
view messages context =
    let
        game : Game
        game =
            context.game
    in
    Html.section
        (Html.Attributes.class "hud"
            :: (case context.arrangement of
                    Layout.PanelBeside width ->
                        [ Html.Attributes.style "width" (String.fromInt width ++ "px") ]

                    Layout.BoardAbove _ ->
                        []
               )
        )
        [ title
        , Html.h2 [] [ Html.text (Level.name (Game.level game)) ]
        , Html.p [ Html.Attributes.class "briefing" ] [ Html.text (Level.briefing (Game.level game)) ]
        , -- A live region: screen readers announce each change (it changes
          -- only when the game's phase or the clock's state does).
          Html.p
            [ Html.Attributes.class "status"
            , Html.Attributes.attribute "role" "status"
            , Html.Attributes.attribute "aria-live" "polite"
            ]
            [ Html.text (statusText context.clock game) ]
        , Html.div [ Html.Attributes.class "row" ]
            [ Html.p [ Html.Attributes.class "stat" ] [ Html.text ("Budget: " ++ String.fromInt (Game.budget game)) ]
            , Html.p [ Html.Attributes.class "stat" ] [ Html.text ("Keep HP: " ++ String.fromInt (Game.keepHp game)) ]
            , if Game.waveCount game > 1 then
                Html.p [ Html.Attributes.class "stat" ] [ Html.text ("Wave " ++ String.fromInt (Game.wave game) ++ " of " ++ String.fromInt (Game.waveCount game)) ]

              else
                Html.text ""
            , case Game.reserveTarget game of
                Just target ->
                    Html.p [ Html.Attributes.class "stat" ] [ Html.text ("Reserve heads for: " ++ targetName target) ]

                Nothing ->
                    Html.text ""
            , viewGates game
            , case Game.status game of
                Planning ->
                    Html.p [] [ Html.text (String.fromInt (List.length (Game.waiting game)) ++ " ordered") ]

                BetweenWaves ->
                    Html.p [] [ Html.text (String.fromInt (List.length (Game.waiting game)) ++ " ordered") ]

                Assault _ ->
                    viewBattleCounts game

                Over _ ->
                    viewBattleCounts game
            ]
        , Html.div [ Html.Attributes.class "row" ]
            [ Html.div [ Html.Attributes.class "group" ]
                (Html.span [] [ Html.text "Unit:" ] :: List.map (unitButton messages game (UnitChoice.selected context.unitChoice)) (Level.units (Game.level game)))
            , Html.div [ Html.Attributes.class "group" ]
                (Html.span [] [ Html.text "Send to:" ] :: List.map (deployButton messages (UnitChoice.selected context.unitChoice) game) (Level.lanes (Game.level game)))
            ]
        , viewQueue messages game
        , Html.p [ Html.Attributes.class "unit-description" ] [ Html.text (unitText (UnitChoice.selected context.unitChoice)) ]
        , viewCommands messages context
        , viewDefenders (Game.level game)
        , -- Kept in view at the panel's bottom when the panel has to
          -- scroll (style.css), so a long queue can't hide Start assault.
          Html.div [ Html.Attributes.class "row controls" ]
            [ case Game.status game of
                Planning ->
                    Html.button [ Html.Attributes.class "primary", Html.Events.onClick messages.startAssault ] [ Html.text "Start assault" ]

                BetweenWaves ->
                    Html.button [ Html.Attributes.class "primary", Html.Events.onClick messages.startAssault ] [ Html.text ("Start wave " ++ String.fromInt (Game.wave game)) ]

                Over Victory ->
                    -- The next level, if it can be played. (With the dev
                    -- server's ?level=, a locked level can be won without
                    -- unlocking the one after it.) After the last level,
                    -- the campaign is won.
                    case Campaign.next (Game.level game) context.campaign of
                        Just nextLevel ->
                            if Campaign.canPlay nextLevel context.campaign then
                                Html.button [ Html.Attributes.class "primary", Html.Events.onClick (messages.chooseLevel nextLevel) ]
                                    [ Html.text ("Next level: " ++ Level.name nextLevel) ]

                            else
                                Html.text ""

                        Nothing ->
                            Html.p [ Html.Attributes.class "campaign-won" ] [ Html.text "That was the last level: you have won every level." ]

                Assault _ ->
                    Html.text ""

                Over Defeat ->
                    Html.text ""
            , if Clock.isPaused context.clock then
                Html.button [ Html.Attributes.class "primary", Html.Events.onClick messages.resume ] [ Html.text "Resume" ]

              else if inAssault game then
                Html.button [ Html.Events.onClick messages.pause ] [ Html.text "Pause" ]

              else
                Html.text ""
            , if inAssault game then
                case Clock.speed context.clock of
                    Clock.Normal ->
                        Html.button [ Html.Events.onClick (messages.changeSpeed Clock.Double) ] [ Html.text "Speed up (2×)" ]

                    Clock.Double ->
                        Html.button [ Html.Events.onClick (messages.changeSpeed Clock.Normal) ] [ Html.text "Slow down (1×)" ]

              else
                Html.text ""
            , Html.button [ Html.Events.onClick messages.restart ] [ Html.text "Restart" ]
            , Html.button [ Html.Events.onClick messages.returnToLevelSelect ] [ Html.text "Back to levels" ]
            , if context.devControls then
                Html.button [ Html.Events.onClick messages.toggleFrameTimeReadout ]
                    [ Html.text
                        (case FrameReadout.summary context.frameReadout of
                            Just _ ->
                                "Hide frame time (F)"

                            Nothing ->
                                "Show frame time (F)"
                        )
                    ]

              else
                Html.text ""
            , case FrameReadout.summary context.frameReadout of
                Just text ->
                    Html.p [ Html.Attributes.class "readout" ] [ Html.text text ]

                Nothing ->
                    Html.text ""
            ]
        , -- Last in the panel, so when it grows (a long tower description
          -- wraps to two or three lines) it pushes nothing down: the Phase 8
          -- player review saw it push Pause and Restart down mid-battle.
          Html.p [ Html.Attributes.class "hover-line" ]
            [ case context.hoveredTile |> Maybe.andThen (hoverText game) of
                Just text ->
                    Html.span [ Html.Attributes.class "hover-info" ] [ Html.text text ]

                Nothing ->
                    Html.text ""
            ]
        ]


{-| What a unit does, then its numbers, from its stats.
-}
unitText : UnitKind -> String
unitText kind =
    let
        stats : Unit.Stats
        stats =
            Unit.stats kind
    in
    stats.description
        ++ " "
        ++ String.fromInt stats.maxHp
        ++ " HP, speed "
        ++ String.fromFloat (Speed.inMetersPerSecond stats.speed)
        ++ ", hits the keep for "
        ++ String.fromInt stats.keepDamage
        ++ "."


{-| The orders not yet on the field, in order: each run of the same unit
on the same lane as one entry ("2 × Ram → North"; just "2 × Ram" on a
level with one lane), with a button that takes back the run's last
order. Nothing when nothing waits.
-}
viewQueue : Messages msg -> Game -> Html msg
viewQueue messages game =
    let
        -- Once the game is over, orders still waiting can neither enter
        -- nor be taken back, so the queue goes.
        stillWaiting : List Game.Order
        stillWaiting =
            case Game.status game of
                Over _ ->
                    []

                Planning ->
                    Game.waiting game

                BetweenWaves ->
                    Game.waiting game

                Assault _ ->
                    Game.waiting game
    in
    case runsOf 0 stillWaiting of
        [] ->
            Html.text ""

        runs ->
            Html.div [ Html.Attributes.class "queue" ]
                (Html.span [] [ Html.text "Queue:" ] :: List.map (viewRun messages (List.length (Level.lanes (Game.level game)) > 1)) runs)


{-| A run of orders: the order, how many in a row, and the place in the
queue of its last one.
-}
type alias Run =
    { order : Game.Order, count : Int, last : Int }


runsOf : Int -> List Game.Order -> List Run
runsOf place orders =
    case orders of
        [] ->
            []

        first :: _ ->
            let
                count : Int
                count =
                    orders |> takeWhileEqual first |> List.length
            in
            { order = first, count = count, last = place + count - 1 }
                :: runsOf (place + count) (List.drop count orders)


takeWhileEqual : a -> List a -> List a
takeWhileEqual item list =
    case list of
        first :: rest ->
            if first == item then
                first :: takeWhileEqual item rest

            else
                []

        [] ->
            []


viewRun : Messages msg -> Bool -> Run -> Html msg
viewRun messages namingLanes run =
    let
        name : String
        name =
            (Unit.stats run.order.kind).name
    in
    Html.span [ Html.Attributes.class "queue-run" ]
        [ Html.text
            (String.fromInt run.count
                ++ " × "
                ++ name
                ++ (if namingLanes then
                        " → " ++ Level.laneName run.order.lane

                    else
                        ""
                   )
            )
        , Html.button
            [ Html.Events.onClick (messages.takeBackOrder run.last run.order)
            , Html.Attributes.attribute "aria-label"
                ("Take back one "
                    ++ name
                    ++ (if namingLanes then
                            " from " ++ Level.laneName run.order.lane

                        else
                            ""
                       )
                )
            , Html.Attributes.title "Take back one"
            ]
            [ Html.text "−" ]
        ]


{-| The level's commands, if it offers any: a button each, and one line
saying what they do, or, while aiming, where to click.
-}
viewCommands : Messages msg -> Context -> Html msg
viewCommands messages context =
    case Level.commands (Game.level context.game) of
        [] ->
            Html.text ""

        offered ->
            let
                aim : Aim
                aim =
                    aimed context.aim context.game

                line : String
                line =
                    case aim of
                        Aiming command ->
                            case (Command.stats command).effect of
                                Command.Hasten _ ->
                                    "Click the board where your units should rally."

                        NotAiming ->
                            String.join " " (List.map (\command -> (Command.stats command).description) offered)
                                ++ (if not (inAssault context.game) then
                                        " Use it once the assault is under way."

                                    else if List.isEmpty (Game.units context.game) then
                                        " Use it once your units are on the field."

                                    else
                                        ""
                                   )
            in
            Html.div []
                [ Html.div [ Html.Attributes.class "row" ]
                    [ Html.div [ Html.Attributes.class "group" ]
                        (Html.span [] [ Html.text "Command:" ] :: List.map (commandButton messages context.game aim) offered)
                    ]
                , Html.p [ Html.Attributes.class "command-description" ] [ Html.text line ]
                ]


commandButton : Messages msg -> Game -> Aim -> Command -> Html msg
commandButton messages game aim command =
    let
        stats : Command.Stats
        stats =
            Command.stats command

        cooldownSeconds : Int
        cooldownSeconds =
            Clock.toSeconds (Game.commandCooldown command game)

        label : String
        label =
            if aim == Aiming command then
                "Cancel " ++ String.toLower stats.name

            else if cooldownSeconds > 0 then
                stats.name ++ " (ready in " ++ String.fromInt cooldownSeconds ++ " s)"

            else
                stats.name ++ " (cost " ++ String.fromInt stats.cost ++ ")"
    in
    Html.button
        [ Html.Events.onClick (messages.aimCommand command)
        , Html.Attributes.disabled (not (Game.canCommand command game))
        , Html.Attributes.attribute "aria-pressed"
            (if aim == Aiming command then
                "true"

             else
                "false"
            )
        ]
        [ Html.text label ]


statusText : Clock -> Game -> String
statusText clock game =
    case Clock.pausedBecause clock of
        Just Clock.TabHidden ->
            "Paused (the tab was hidden)."

        Just Clock.PlayerPaused ->
            "Paused."

        Nothing ->
            runningStatusText clock game


runningStatusText : Clock -> Game -> String
runningStatusText clock game =
    case Game.status game of
        Planning ->
            "Planning: pick a unit, send it to a lane (button or click the lane), then start the assault. You can keep sending units once it's under way."

        BetweenWaves ->
            let
                next : Int
                next =
                    Game.wave game

                -- Whether the coming wave brings towers (a level may add
                -- only budget).
                newTowers : Bool
                newTowers =
                    Game.comingWave game
                        |> Maybe.map (\coming -> not (List.isEmpty coming.towers))
                        |> Maybe.withDefault False
            in
            "Wave "
                ++ String.fromInt (next - 1)
                ++ " is over"
                ++ (if newTowers then
                        " and new towers stand"

                    else
                        ""
                   )
                ++ (case Game.reserveAnswered game of
                        Just target ->
                            ". The reserve went up beside " ++ targetName target

                        Nothing ->
                            ""
                   )
                ++ ". Send units for wave "
                ++ String.fromInt next
                ++ ", then start it."

        Assault Stalled ->
            "Your units are spent and the keep still stands. Send more, or restart."

        Assault Running ->
            if List.isEmpty (Game.units game) && List.isEmpty (Game.waiting game) && not (List.isEmpty (Game.brokenGates game)) then
                -- Only the rebuilding goes on: say what waiting costs.
                "Your units are spent and the defenders are rebuilding. Send more before the gate closes, or restart."

            else
                case Clock.speed clock of
                    Clock.Normal ->
                        "Assault in progress." ++ waveRule game

                    Clock.Double ->
                        "Assault in progress (2× speed)." ++ waveRule game

        Over Victory ->
            "Victory! The keep has fallen. "
                ++ String.fromInt (Game.budget game)
                ++ " budget left, "
                ++ countOf (Game.survivors game) "unit" "units"
                ++ " survived."

        Over Defeat ->
            "Defeat: the assault is spent and the keep still stands."


{-| While a wave with another after it runs: what ends it. In the last wave
an empty field waits for more units instead, so there is nothing to say.
-}
waveRule : Game -> String
waveRule game =
    if Game.wave game < Game.waveCount game then
        " This wave ends when none of your units are left; unspent budget carries over."

    else
        ""


{-| Where the reserve goes, in words: a road's name, or "every road".
-}
targetName : Game.ReserveTarget -> String
targetName target =
    case target of
        Game.EveryLane ->
            "every road"

        Game.Beside lane ->
            Level.laneName lane


{-| A line for each kind of tower on the level, then a reserve, gates and tar if it
has any, saying what each does.
-}
viewDefenders : Level -> Html msg
viewDefenders level =
    let
        towerLine : Tower.TowerKind -> Maybe (Html msg)
        towerLine kind =
            Level.firstWaveOf kind level
                |> Maybe.map
                    (\waveNumber ->
                        line
                            ((Tower.stats kind).name
                                ++ (if waveNumber > 1 then
                                        " (from wave " ++ String.fromInt waveNumber ++ ")"

                                    else
                                        ""
                                   )
                            )
                            (Tower.stats kind).description
                    )

        line : String -> String -> Html msg
        line name description =
            Html.li [] [ Html.text (name ++ ": " ++ description) ]
    in
    Html.div [ Html.Attributes.class "defenders" ]
        [ Html.span [] [ Html.text "Defenders:" ]
        , Html.ul []
            (List.filterMap towerLine Tower.all
                ++ (if List.all (.reserve >> List.isEmpty) (Level.waves level) then
                        []

                    else
                        [ line "Reserve" Level.reserveDescription ]
                   )
                ++ (if List.isEmpty (Level.gates level) then
                        []

                    else
                        [ line "Gate" (Level.gateDescription level) ]
                   )
                ++ (if List.isEmpty (Level.tarPits level) then
                        []

                    else
                        [ line "Tar" Level.tarPitDescription ]
                   )
            )
        ]


{-| What the hovered tile holds, if anything worth describing: a tower (its
HP and what it does, or how many towers a lookout is speeding up), a gate,
or tar.
-}
hoverText : Game -> Tile -> Maybe String
hoverText game tile =
    let
        level : Level
        level =
            Game.level game
    in
    case List.filter (\tower -> tower.tile == tile) (Game.towers game) of
        tower :: _ ->
            let
                stats : Tower.Stats
                stats =
                    Tower.stats tower.kind
            in
            Just
                (case tower.condition of
                    Game.Standing standing ->
                        stats.name
                            ++ " ("
                            ++ String.fromInt (Hp.left standing.hp)
                            ++ "/"
                            ++ String.fromInt stats.maxHp
                            ++ " HP): "
                            ++ (case stats.role of
                                    Tower.Shoots _ ->
                                        stats.description

                                    Tower.Spots _ ->
                                        "speeding up " ++ countOf (List.length (Game.spedUpBy tile game)) "tower" "towers" ++ ", outlined in white."
                               )

                    Game.Destroyed ->
                        stats.name ++ ": destroyed."
                )

        [] ->
            if List.any (\site -> site.tile == tile) (Level.gates level) then
                case List.filter (\gate -> gate.tile == tile) (Game.gates game) of
                    gate :: _ ->
                        Just ("Gate (" ++ String.fromInt (Hp.left gate.hp) ++ "/" ++ String.fromInt (Hp.most gate.hp) ++ " HP): " ++ Level.gateDescription level)

                    [] ->
                        Just
                            (case List.filter (\broken -> broken.gate.tile == tile) (Game.brokenGates game) of
                                rebuilding :: _ ->
                                    "Gate: broken; " ++ rebuiltText rebuilding ++ "."

                                [] ->
                                    "Gate: broken."
                            )

            else if List.member tile (Level.tarPits level) then
                Just ("Tar: " ++ Level.tarPitDescription)

            else
                Nothing


{-| When a broken gate stands again, or what holds it open.
-}
rebuiltText : Game.BrokenGate -> String
rebuiltText { left } =
    if Ticks.isZero left then
        "your units hold it open"

    else
        "rebuilt in " ++ String.fromInt (Clock.toSeconds left) ++ " s"


countOf : Int -> String -> String -> String
countOf n one many =
    if n == 1 then
        "1 " ++ one

    else
        String.fromInt n ++ " " ++ many


{-| Each standing gate's HP, if the level has gates at all.
-}
viewGates : Game -> Html msg
viewGates game =
    if List.isEmpty (Level.gates (Game.level game)) then
        Html.text ""

    else
        Html.p [ Html.Attributes.class "stat" ]
            [ Html.text
                (case List.map (\gate -> String.fromInt (Hp.left gate.hp) ++ " / " ++ String.fromInt (Hp.most gate.hp) ++ " HP") (Game.gates game) ++ List.map rebuiltText (Game.brokenGates game) of
                    [] ->
                        "Gates: all broken"

                    states ->
                        "Gates: " ++ String.join ", " states
                )
            ]


viewBattleCounts : Game -> Html msg
viewBattleCounts game =
    Html.p []
        [ Html.text
            (String.fromInt (List.length (Game.units game))
                ++ " on the field, "
                ++ String.fromInt (List.length (Game.waiting game))
                ++ " waiting to enter"
            )
        ]


{-| A unit's button: its name and cost, and, if the level limits it, how
many more may be used this game.
-}
unitButton : Messages msg -> Game -> UnitKind -> UnitKind -> Html msg
unitButton messages game selected kind =
    let
        stats : Unit.Stats
        stats =
            Unit.stats kind

        left : String
        left =
            case Game.remaining kind game of
                Just count ->
                    ", " ++ String.fromInt count ++ " left"

                Nothing ->
                    ""
    in
    Html.button
        [ Html.Events.onClick (messages.selectUnitType kind)
        , Html.Attributes.attribute "aria-pressed"
            (if kind == selected then
                "true"

             else
                "false"
            )
        ]
        [ Html.text (stats.name ++ " (cost " ++ String.fromInt stats.cost ++ left ++ ")") ]


deployButton : Messages msg -> UnitKind -> Game -> Lane -> Html msg
deployButton messages selected game lane =
    Html.button
        [ Html.Events.onClick (messages.deployToLane lane)
        , Html.Attributes.disabled (not (Game.canDeploy selected game))
        ]
        [ Html.text ("Deploy to " ++ Level.laneName lane ++ " lane") ]


{-| Whether the assault is running: the only time anything moves, so the
only time Pause and the speed control apply. Every status is named, so a
new one is a compile error here until it says whether it counts.
-}
inAssault : Game -> Bool
inAssault game =
    case Game.status game of
        Assault _ ->
            True

        Planning ->
            False

        BetweenWaves ->
            False

        Over _ ->
            False
