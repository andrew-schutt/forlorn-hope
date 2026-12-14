port module Main exposing (Effect(..), LevelList, Model, Msg(..), Ring, Screen(..), Session, init, keyDecoder, main, rangeRings, startCampaign, update, updateWithEffect, view, wantsAnimationFrames)

import Angle
import Browser
import Browser.Events exposing (Visibility(..))
import Color
import Direction3d
import FrameReadout exposing (FrameReadout)
import Game exposing (Game, Outcome(..), Status(..))
import Game.Board exposing (Tile)
import Game.Campaign as Campaign exposing (Campaign, Standing(..))
import Game.Clock as Clock exposing (Clock)
import Game.Level as Level exposing (Lane, Level)
import Game.Tower as Tower
import Game.Unit as Unit exposing (UnitKind)
import Game.World exposing (WorldCoordinates)
import Html exposing (Html)
import Html.Attributes
import Html.Events
import Illuminance
import Json.Decode as Decode exposing (Decoder)
import Json.Encode as Encode
import Length
import LevelInPlay exposing (LevelInPlay)
import Point2d
import Random
import Render.Bars
import Render.Board
import Render.Camera
import Render.Layout as Layout exposing (Window)
import Render.Picking as Picking
import Render.Rings
import Render.Shots
import Render.Structures
import Render.Units
import SavedProgress
import Scene3d
import Scene3d.Light as Light
import UnitChoice exposing (UnitChoice)



-- MODEL


{-| `window` is the browser window's inner size in CSS pixels, kept up to
date as it is resized; the board takes what the side panel leaves.
`pixelRatio` is the screen's `devicePixelRatio` when the page loaded.
`devControls` shows the frame-time button: on for the dev server, off in
the hosted game (the owner's choice, Phase 9; the F key works in both).
-}
type alias Model =
    { campaign : Campaign
    , screen : Screen
    , frameReadout : FrameReadout
    , window : Window
    , pixelRatio : Float
    , devControls : Bool
    }


{-| What the player is looking at.

  - `ChoosingLevel list`: the list of levels (`LevelList`).
  - `Playing session`: a level being played. Everything that only makes
    sense while playing lives in the session, so entering or leaving a
    level builds a fresh one and nothing stale can carry over.

-}
type Screen
    = ChoosingLevel LevelList
    | Playing Session


{-| The list of levels: `seed` is the random state the next level chosen
starts from; `confirmingReset` is whether it is asking "forget your
progress?" after "Reset progress" was clicked. Leaving the list forgets
the question.
-}
type alias LevelList =
    { seed : Random.Seed
    , confirmingReset : Bool
    }


{-| What the page is asked to do outside the app after a message. Saved
progress is the only one: whenever the won levels change (a first win, or
a reset), their names go to `main.js` through the `saveProgress` port to
be kept in `localStorage`. A value, not a `Cmd`, so tests can see it.
-}
type Effect
    = NoEffect
    | SaveProgress (List String)


{-| The page's one port (the owner approved it under hard rule 5, Phase 9):
`main.js` stores what it is given in `localStorage`.
-}
port saveProgress : Encode.Value -> Cmd msg


{-| A level being played: the game and its board, the clock that ticks it,
the unit the deploy buttons send, and the tile under the mouse.
-}
type alias Session =
    { play : LevelInPlay
    , clock : Clock
    , unitChoice : UnitChoice
    , hoveredTile : Maybe Tile
    }


type Msg
    = ChooseLevel Level
    | ReturnToLevelSelect
    | SelectUnitType UnitKind
    | DeployToLane Lane
    | StartAssault
    | PauseGame
    | ResumeGame
    | ChangeSpeed Clock.Speed
    | RestartGame
    | ToggleFrameTimeReadout
    | PointAtTile (Maybe Tile)
    | FrameElapsed Float
    | TabVisibilityChanged Visibility
    | WindowResized Int Int
    | AskToResetProgress
    | ResetProgress
    | KeepProgress


{-| What `main.js` passes at the start: the window's inner size and the
screen's pixel ratio, the progress it read from `localStorage` (the won
levels' names; nothing won if there was none or it can't be read), and,
for test runs only, the page's `?level=` name (`null`, so `Nothing`, in a
production build).
-}
type alias Flags =
    { testLevel : Maybe String
    , window : Window
    , pixelRatio : Float
    , savedProgress : List String
    , devControls : Bool
    }


{-| The flags, each field decoded on its own: a missing or malformed field
falls back to its default (no test level, the smallest window the game
supports, a pixel ratio of 1) and leaves the others alone. So a wrong shape
from `main.js` starts the game anyway instead of throwing at start-up.
-}
flagsDecoder : Decoder Flags
flagsDecoder =
    Decode.map5 Flags
        (withDefault defaultFlags.testLevel (Decode.field "testLevel" (Decode.nullable Decode.string)))
        (withDefault defaultFlags.window
            (Decode.field "window"
                (Decode.map2 Window
                    (Decode.field "width" Decode.int)
                    (Decode.field "height" Decode.int)
                )
            )
        )
        (withDefault defaultFlags.pixelRatio (Decode.field "pixelRatio" Decode.float))
        (withDefault defaultFlags.savedProgress (Decode.field "savedProgress" SavedProgress.decoder))
        (withDefault defaultFlags.devControls (Decode.field "devControls" Decode.bool))


{-| What a flag is when `main.js` leaves it out or passes the wrong shape:
no test level, the smallest window the game supports, a pixel ratio of 1,
nothing won, and no developer controls (as in the hosted game).
-}
defaultFlags : Flags
defaultFlags =
    { testLevel = Nothing, window = Layout.smallestWindow, pixelRatio = 1, savedProgress = [], devControls = False }


withDefault : a -> Decoder a -> Decoder a
withDefault fallback decoder =
    Decode.oneOf [ decoder, Decode.succeed fallback ]


{-| The built-in campaign, on the list of levels, in the window `main.js`
measured. On the dev server a built-in level named by `testLevel` starts
being played at once, locked or not. Any other name is ignored.
-}
init : Decode.Value -> ( Model, Cmd Msg )
init json =
    let
        flags : Flags
        flags =
            Decode.decodeValue flagsDecoder json
                |> Result.withDefault defaultFlags

        seed : Random.Seed
        seed =
            Random.initialSeed 2026

        campaignStart : Model
        campaignStart =
            startCampaign Level.all seed
                |> (\model ->
                        { model
                            | window = flags.window
                            , pixelRatio = flags.pixelRatio
                            , devControls = flags.devControls
                            , campaign = Campaign.restore flags.savedProgress model.campaign
                        }
                   )
    in
    case List.filter (\level -> Just (Level.name level) == flags.testLevel) Level.all of
        level :: _ ->
            ( { campaignStart | screen = Playing (startSession level seed) }, Cmd.none )

        [] ->
            ( campaignStart, Cmd.none )


{-| The app at the start of a campaign over these levels: on the list of
levels, nothing won, in the smallest window the game supports at 1x.
`seed` is the random state the first level chosen starts from.

@test-helper: tests start campaigns of their own levels; the game starts
the built-in one through `init`.

-}
startCampaign : List Level -> Random.Seed -> Model
startCampaign levels seed =
    { campaign = Campaign.start levels
    , screen = ChoosingLevel { seed = seed, confirmingReset = False }
    , frameReadout = FrameReadout.hidden
    , window = Layout.smallestWindow
    , pixelRatio = 1
    , devControls = False
    }


{-| A fresh session on a level: a new game from `seed`, a running clock,
nothing hovered, and the level's first unit selected.
-}
startSession : Level -> Random.Seed -> Session
startSession level seed =
    { play = LevelInPlay.start level seed
    , clock = Clock.start
    , unitChoice = UnitChoice.forLevel level
    , hoveredTile = Nothing
    }



-- UPDATE


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    updateWithEffect msg model
        |> Tuple.mapSecond perform


{-| `update`, with what it asks of the page as a value tests can check.
Progress is saved whenever the won levels change, and only then.
-}
updateWithEffect : Msg -> Model -> ( Model, Effect )
updateWithEffect msg model =
    let
        updated : Model
        updated =
            recordVictory (updateModel msg model)

        won : List String
        won =
            Campaign.wonNames updated.campaign
    in
    if won /= Campaign.wonNames model.campaign then
        ( updated, SaveProgress won )

    else
        ( updated, NoEffect )


perform : Effect -> Cmd Msg
perform effect =
    case effect of
        NoEffect ->
            Cmd.none

        SaveProgress won ->
            saveProgress (SavedProgress.encode won)


{-| If the level being played has just been won, note it in the campaign.
Recording a win twice changes nothing, so this can run after every message.
-}
recordVictory : Model -> Model
recordVictory model =
    case model.screen of
        Playing session ->
            case Game.status (gameOf session) of
                Over Victory ->
                    { model | campaign = Campaign.recordWin (Game.level (gameOf session)) model.campaign }

                Over Defeat ->
                    model

                Planning ->
                    model

                BetweenWaves ->
                    model

                Assault ->
                    model

        ChoosingLevel _ ->
            model


updateModel : Msg -> Model -> Model
updateModel msg model =
    case model.screen of
        ChoosingLevel list ->
            updateLevelSelect msg list model

        Playing session ->
            updatePlaying msg session model


{-| Messages on the list of levels. It has no game, board or readout, so
everything but choosing a level and resizing the window is ignored here.
Every message is listed, so a new one is a compile error until this screen
says what it does.
-}
updateLevelSelect : Msg -> LevelList -> Model -> Model
updateLevelSelect msg list model =
    case msg of
        ChooseLevel level ->
            chooseLevel level list.seed model

        AskToResetProgress ->
            -- Only once something is won (the button shows only then).
            if List.isEmpty (Campaign.wonNames model.campaign) then
                model

            else
                { model | screen = ChoosingLevel { list | confirmingReset = True } }

        ResetProgress ->
            -- Only as the answer to "forget your progress?".
            if list.confirmingReset then
                { model
                    | campaign = Campaign.reset model.campaign
                    , screen = ChoosingLevel { list | confirmingReset = False }
                }

            else
                model

        KeepProgress ->
            { model | screen = ChoosingLevel { list | confirmingReset = False } }

        WindowResized width height ->
            { model | window = { width = width, height = height } }

        ReturnToLevelSelect ->
            model

        SelectUnitType _ ->
            model

        DeployToLane _ ->
            model

        StartAssault ->
            model

        PauseGame ->
            model

        ResumeGame ->
            model

        ChangeSpeed _ ->
            model

        RestartGame ->
            model

        ToggleFrameTimeReadout ->
            model

        PointAtTile _ ->
            model

        FrameElapsed _ ->
            model

        TabVisibilityChanged _ ->
            model


{-| Messages while a level is being played. Every message is listed, so a
new one is a compile error until this screen says what it does.
-}
updatePlaying : Msg -> Session -> Model -> Model
updatePlaying msg session model =
    let
        withSession : Session -> Model
        withSession changed =
            { model | screen = Playing changed }
    in
    case msg of
        ChooseLevel level ->
            -- "Next level" after a victory. The new game continues from the
            -- current game's random state, so replays roll differently.
            chooseLevel level (Game.seed (gameOf session)) model

        ReturnToLevelSelect ->
            { model | screen = ChoosingLevel { seed = Game.seed (gameOf session), confirmingReset = False } }

        WindowResized width height ->
            -- The board moved under the mouse, so the hovered tile is
            -- stale; the next mouse move picks again.
            { model
                | window = { width = width, height = height }
                , screen = Playing { session | hoveredTile = Nothing }
            }

        FrameElapsed deltaMs ->
            let
                ( ticks, clock ) =
                    Clock.advance deltaMs session.clock
            in
            { model
                | screen = Playing (changeGame (Game.steps ticks) { session | clock = clock })
                , frameReadout = FrameReadout.record deltaMs model.frameReadout
            }

        ToggleFrameTimeReadout ->
            { model | frameReadout = FrameReadout.toggle model.frameReadout }

        SelectUnitType kind ->
            withSession { session | unitChoice = UnitChoice.select kind session.unitChoice }

        DeployToLane lane ->
            withSession (changeGame (Game.deploy (UnitChoice.selected session.unitChoice) lane) session)

        StartAssault ->
            withSession (changeGame Game.startAssault session)

        PauseGame ->
            -- Only the assault has anything moving to pause.
            if inAssault (gameOf session) then
                withSession { session | clock = Clock.pause Clock.PlayerPaused session.clock }

            else
                model

        ResumeGame ->
            withSession { session | clock = Clock.resume session.clock }

        ChangeSpeed speed ->
            -- The speed control is shown only during the assault.
            if inAssault (gameOf session) then
                withSession { session | clock = Clock.setSpeed speed session.clock }

            else
                model

        RestartGame ->
            -- A pause belongs to the assault it interrupted, not to the new
            -- game; the chosen speed is the player's, so it stays. The
            -- selected unit goes back to the level's first, as on a fresh
            -- level (the owner's choice: a player once restarted and sent
            -- 15 scouts thinking footmen were selected).
            withSession
                (changeGame Game.restart
                    { session
                        | clock = Clock.restart session.clock
                        , unitChoice = UnitChoice.forLevel (Game.level (gameOf session))
                    }
                )

        PointAtTile tile ->
            withSession { session | hoveredTile = tile }

        TabVisibilityChanged Hidden ->
            case Game.status (gameOf session) of
                Assault ->
                    withSession { session | clock = Clock.pause Clock.TabHidden session.clock }

                -- Nothing is moving while planning, between waves or after
                -- the end, so there is nothing to protect by pausing.
                Planning ->
                    model

                BetweenWaves ->
                    model

                Over _ ->
                    model

        TabVisibilityChanged Visible ->
            model

        -- Progress is reset from the list of levels only.
        AskToResetProgress ->
            model

        ResetProgress ->
            model

        KeepProgress ->
            model


{-| Start playing a level from the list or from "Next level", if the
campaign has unlocked it, from the random state `seed`.
-}
chooseLevel : Level -> Random.Seed -> Model -> Model
chooseLevel level seed model =
    if Campaign.canPlay level model.campaign then
        { model | screen = Playing (startSession level seed) }

    else
        model


{-| Whether the assault is running: the only time anything moves, so the
only time Pause and the speed control apply. Every status is named, so a
new one is a compile error here until it says whether it counts.
-}
inAssault : Game -> Bool
inAssault game =
    case Game.status game of
        Assault ->
            True

        Planning ->
            False

        BetweenWaves ->
            False

        Over _ ->
            False


gameOf : Session -> Game
gameOf session =
    LevelInPlay.game session.play


changeGame : (Game -> Game) -> Session -> Session
changeGame change session =
    { session | play = LevelInPlay.mapGame change session.play }



-- SUBSCRIPTIONS


subscriptions : Model -> Sub Msg
subscriptions model =
    Sub.batch
        [ Browser.Events.onVisibilityChange TabVisibilityChanged
        , Browser.Events.onKeyDown keyDecoder
        , Browser.Events.onResize WindowResized
        , if wantsAnimationFrames model then
            Browser.Events.onAnimationFrameDelta FrameElapsed

          else
            Sub.none
        ]


{-| Animation frames drive the simulation and the frame-time readout. They are
only needed while a level is being played, and there only while the assault
has something moving (it isn't stalled) or the readout is shown, and never
while paused; otherwise the app doesn't redraw every frame. The list of
levels never needs them.
-}
wantsAnimationFrames : Model -> Bool
wantsAnimationFrames model =
    case model.screen of
        Playing session ->
            not (Clock.isPaused session.clock)
                && ((inAssault (gameOf session) && not (Game.isStalled (gameOf session)))
                        || FrameReadout.isShown model.frameReadout
                   )

        ChoosingLevel _ ->
            False


{-| Keyboard shortcuts: F toggles the frame-time readout. Other keys, F with
Ctrl/Cmd/Alt (so the browser's Find still works), and auto-repeat from a held
key produce no message.
-}
keyDecoder : Decoder Msg
keyDecoder =
    Decode.map5
        (\key ctrl meta alt repeat ->
            String.toLower key == "f" && not (ctrl || meta || alt || repeat)
        )
        (Decode.field "key" Decode.string)
        (flag "ctrlKey")
        (flag "metaKey")
        (flag "altKey")
        (flag "repeat")
        |> Decode.andThen
            (\isShortcut ->
                if isShortcut then
                    Decode.succeed ToggleFrameTimeReadout

                else
                    Decode.fail "not a shortcut"
            )


{-| A boolean field of a keyboard event, treated as false when absent.
-}
flag : String -> Decoder Bool
flag name =
    Decode.oneOf [ Decode.field name Decode.bool, Decode.succeed False ]



-- VIEW


view : Model -> Html Msg
view model =
    case model.screen of
        ChoosingLevel list ->
            Html.main_ [ Html.Attributes.class "layout" ]
                [ title, viewLevelSelect list model.campaign ]

        Playing session ->
            -- The HUD in a side panel and the board filling the rest of
            -- the window (Render.Layout), so nothing needs a scroll.
            Html.main_ [ Html.Attributes.class "playing" ]
                (viewPlaying model session)


title : Html msg
title =
    Html.h1 [] [ Html.text "Forlorn Hope" ]


{-| The list of levels (Phase 9): what the game is, how many levels are
won, the next level's briefing (or that every level is won), and the
levels as a compact grid of cards grouped by chapter, small enough for a
1280 x 720 window. A locked level shows its name but never its briefing,
which could give away its answer; a won level's briefing is its card's
tooltip.
-}
viewLevelSelect : LevelList -> Campaign -> Html Msg
viewLevelSelect list campaign =
    let
        standings : List ( Level, Standing )
        standings =
            Campaign.levels campaign

        wonCount : Int
        wonCount =
            List.length (Campaign.wonNames campaign)

        total : Int
        total =
            List.length standings
    in
    Html.section [ Html.Attributes.class "levels" ]
        [ Html.p [ Html.Attributes.class "intro" ]
            [ Html.text "You command the siege. Choose your units, send them down the roads past the defenders' towers, and take the keep." ]
        , howToPlay
        , Html.div [ Html.Attributes.class "heading" ]
            [ Html.h2 [] [ Html.text "Choose a level" ]
            , Html.p [ Html.Attributes.class "won-count" ] [ Html.text (String.fromInt wonCount ++ " of " ++ String.fromInt total ++ " won") ]
            ]
        , case List.filter (\( _, standing ) -> standing == Open) standings of
            ( next, _ ) :: _ ->
                Html.p [ Html.Attributes.class "next" ]
                    [ Html.span [ Html.Attributes.class "next-label" ] [ Html.text ("Next: " ++ Level.name next) ]
                    , Html.text (" " ++ Level.briefing next)
                    ]

            [] ->
                if total > 0 && wonCount == total then
                    Html.p [ Html.Attributes.class "campaign-won" ] [ Html.text "Every level won: the siege is over. Play any level again." ]

                else
                    Html.text ""
        , Html.div [ Html.Attributes.class "chapters" ] (List.map viewChapter (byChapter standings))
        , viewReset list campaign
        ]


{-| A few lines on how to play, folded away so the list still fits the
window.
-}
howToPlay : Html msg
howToPlay =
    Html.details [ Html.Attributes.class "how-to-play" ]
        [ Html.summary [] [ Html.text "How to play" ]
        , Html.ol []
            (List.map (\line -> Html.li [] [ Html.text line ])
                [ "Pick a level. Its briefing says what it teaches."
                , "Choose a unit, then send it down a road: press \"Deploy to … lane\" or click the road on the board. Each unit costs budget."
                , "Press \"Start assault\". Your units march on the keep while the towers shoot them. You can send more while budget lasts."
                , "Bring the keep's HP to 0 to win. You lose if your army is gone and you can't afford another unit."
                , "Hover over a tower to see how far it reaches and what it does."
                ]
            )
        ]


{-| The levels in order, numbered from 1, in runs that share a chapter.
Levels in no built-in chapter (test campaigns) are under "Levels".
-}
byChapter : List ( Level, Standing ) -> List ( String, List ( Int, ( Level, Standing ) ) )
byChapter standings =
    let
        titleOf : Level -> String
        titleOf level =
            Level.chapter level |> Maybe.withDefault "Levels"

        add : ( Int, ( Level, Standing ) ) -> List ( String, List ( Int, ( Level, Standing ) ) ) -> List ( String, List ( Int, ( Level, Standing ) ) )
        add (( _, ( level, _ ) ) as entry) groups =
            case groups of
                ( groupTitle, entries ) :: earlier ->
                    if groupTitle == titleOf level then
                        ( groupTitle, entry :: entries ) :: earlier

                    else
                        ( titleOf level, [ entry ] ) :: groups

                [] ->
                    [ ( titleOf level, [ entry ] ) ]
    in
    List.indexedMap (\index choice -> ( index + 1, choice )) standings
        |> List.foldl add []
        |> List.map (Tuple.mapSecond List.reverse)
        |> List.reverse


viewChapter : ( String, List ( Int, ( Level, Standing ) ) ) -> Html Msg
viewChapter ( chapterTitle, entries ) =
    Html.section [ Html.Attributes.class "chapter-group" ]
        [ Html.h3 [ Html.Attributes.class "chapter" ] [ Html.text chapterTitle ]
        , Html.ol [ Html.Attributes.class "level-grid" ] (List.map viewLevelChoice entries)
        ]


{-| "Reset progress", once something is won; it asks before forgetting.
-}
viewReset : LevelList -> Campaign -> Html Msg
viewReset list campaign =
    let
        wonCount : Int
        wonCount =
            List.length (Campaign.wonNames campaign)
    in
    if wonCount == 0 then
        Html.text ""

    else if list.confirmingReset then
        Html.div [ Html.Attributes.class "reset" ]
            [ Html.p []
                [ Html.text
                    ("Forget the "
                        ++ String.fromInt wonCount
                        ++ (if wonCount == 1 then
                                " level you have won?"

                            else
                                " levels you have won?"
                           )
                    )
                ]
            , Html.button [ Html.Events.onClick ResetProgress ] [ Html.text "Yes, forget my progress" ]
            , Html.button [ Html.Attributes.class "primary", Html.Events.onClick KeepProgress ] [ Html.text "Keep my progress" ]
            ]

    else
        Html.div [ Html.Attributes.class "reset" ]
            [ Html.button [ Html.Events.onClick AskToResetProgress ] [ Html.text "Reset progress" ] ]


{-| One level's card: its number, its standing, and a button to play it
(disabled while locked) whose text is just the level's name. A won
level's briefing is the card's tooltip; the open level's is shown above
the grid; a locked level's isn't anywhere.
-}
viewLevelChoice : ( Int, ( Level, Standing ) ) -> Html Msg
viewLevelChoice ( number, ( level, standing ) ) =
    let
        ( standingClass, standingText ) =
            case standing of
                Won ->
                    ( "won", "Won" )

                Open ->
                    ( "open", "Next" )

                Locked ->
                    ( "locked", "Locked" )
    in
    Html.li
        (Html.Attributes.class ("level " ++ standingClass)
            :: (case standing of
                    Won ->
                        [ Html.Attributes.title (Level.briefing level) ]

                    Open ->
                        []

                    Locked ->
                        []
               )
        )
        [ Html.div [ Html.Attributes.class "card-top" ]
            [ Html.span [ Html.Attributes.class "number" ] [ Html.text (String.fromInt number) ]
            , Html.span [ Html.Attributes.class ("standing " ++ standingClass) ] [ Html.text standingText ]
            ]
        , Html.button
            [ Html.Events.onClick (ChooseLevel level)
            , Html.Attributes.disabled (standing == Locked)
            ]
            [ Html.text (Level.name level) ]
        ]


viewPlaying : Model -> Session -> List (Html Msg)
viewPlaying model session =
    let
        level : Level
        level =
            Game.level (gameOf session)
    in
    [ viewHud model session
    , Html.div
        [ Html.Attributes.class "board"
        , Html.Events.on "mousemove" (Decode.map PointAtTile (tileUnderMouse level model.window))
        , Html.Events.on "mouseleave" (Decode.succeed (PointAtTile Nothing))
        , Html.Events.on "click" (laneClick level model.window)
        ]
        [ scene model session ]
    ]


viewHud : Model -> Session -> Html Msg
viewHud model session =
    let
        game : Game
        game =
            gameOf session
    in
    Html.section
        [ Html.Attributes.class "hud"
        , Html.Attributes.style "width" (String.fromInt Layout.panelWidth ++ "px")
        ]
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
            [ Html.text (statusText session.clock game) ]
        , Html.div [ Html.Attributes.class "row" ]
            [ Html.p [ Html.Attributes.class "stat" ] [ Html.text ("Budget: " ++ String.fromInt (Game.budget game)) ]
            , Html.p [ Html.Attributes.class "stat" ] [ Html.text ("Keep HP: " ++ String.fromInt (Game.keepHp game)) ]
            , if Game.waveCount game > 1 then
                Html.p [ Html.Attributes.class "stat" ] [ Html.text ("Wave " ++ String.fromInt (Game.wave game) ++ " of " ++ String.fromInt (Game.waveCount game)) ]

              else
                Html.text ""
            , viewGates game
            , case Game.status game of
                Planning ->
                    Html.p [] [ Html.text (String.fromInt (List.length (Game.waiting game)) ++ " ordered") ]

                BetweenWaves ->
                    Html.p [] [ Html.text (String.fromInt (List.length (Game.waiting game)) ++ " ordered") ]

                Assault ->
                    viewBattleCounts game

                Over _ ->
                    viewBattleCounts game
            ]
        , Html.div [ Html.Attributes.class "row" ]
            [ Html.div [ Html.Attributes.class "group" ]
                (Html.span [] [ Html.text "Unit:" ] :: List.map (unitButton game (UnitChoice.selected session.unitChoice)) (Level.units (Game.level game)))
            , Html.div [ Html.Attributes.class "group" ]
                (Html.span [] [ Html.text "Send to:" ] :: List.map (deployButton (UnitChoice.selected session.unitChoice) game) (Level.lanes (Game.level game)))
            ]
        , Html.p [ Html.Attributes.class "unit-description" ] [ Html.text (Unit.stats (UnitChoice.selected session.unitChoice)).description ]
        , viewDefenders (Game.level game)
        , Html.div [ Html.Attributes.class "row" ]
            [ case Game.status game of
                Planning ->
                    Html.button [ Html.Attributes.class "primary", Html.Events.onClick StartAssault ] [ Html.text "Start assault" ]

                BetweenWaves ->
                    Html.button [ Html.Attributes.class "primary", Html.Events.onClick StartAssault ] [ Html.text ("Start wave " ++ String.fromInt (Game.wave game)) ]

                Over Victory ->
                    -- The next level, if it can be played. (With the dev
                    -- server's ?level=, a locked level can be won without
                    -- unlocking the one after it.) After the last level,
                    -- the campaign is won.
                    case Campaign.next (Game.level game) model.campaign of
                        Just nextLevel ->
                            if Campaign.canPlay nextLevel model.campaign then
                                Html.button [ Html.Attributes.class "primary", Html.Events.onClick (ChooseLevel nextLevel) ]
                                    [ Html.text ("Next level: " ++ Level.name nextLevel) ]

                            else
                                Html.text ""

                        Nothing ->
                            Html.p [ Html.Attributes.class "campaign-won" ] [ Html.text "That was the last level: you have won every level." ]

                Assault ->
                    Html.text ""

                Over Defeat ->
                    Html.text ""
            , if Clock.isPaused session.clock then
                Html.button [ Html.Attributes.class "primary", Html.Events.onClick ResumeGame ] [ Html.text "Resume" ]

              else if inAssault game then
                Html.button [ Html.Events.onClick PauseGame ] [ Html.text "Pause" ]

              else
                Html.text ""
            , if inAssault game then
                case Clock.speed session.clock of
                    Clock.Normal ->
                        Html.button [ Html.Events.onClick (ChangeSpeed Clock.Double) ] [ Html.text "Speed up (2×)" ]

                    Clock.Double ->
                        Html.button [ Html.Events.onClick (ChangeSpeed Clock.Normal) ] [ Html.text "Slow down (1×)" ]

              else
                Html.text ""
            , Html.button [ Html.Events.onClick RestartGame ] [ Html.text "Restart" ]
            , Html.button [ Html.Events.onClick ReturnToLevelSelect ] [ Html.text "Back to levels" ]
            , if model.devControls then
                Html.button [ Html.Events.onClick ToggleFrameTimeReadout ]
                    [ Html.text
                        (case FrameReadout.summary model.frameReadout of
                            Just _ ->
                                "Hide frame time (F)"

                            Nothing ->
                                "Show frame time (F)"
                        )
                    ]

              else
                Html.text ""
            , case FrameReadout.summary model.frameReadout of
                Just text ->
                    Html.p [ Html.Attributes.class "readout" ] [ Html.text text ]

                Nothing ->
                    Html.text ""
            ]
        , -- Last in the panel, so when it grows (a long tower description
          -- wraps to two or three lines) it pushes nothing down: the Phase 8
          -- player review saw it push Pause and Restart down mid-battle.
          Html.p [ Html.Attributes.class "hover-line" ]
            [ case session.hoveredTile |> Maybe.andThen (hoverText game) of
                Just text ->
                    Html.span [ Html.Attributes.class "hover-info" ] [ Html.text text ]

                Nothing ->
                    Html.text ""
            ]
        ]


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
            "Planning: pick a unit, send it to a lane (button or click the lane), then start the assault."

        BetweenWaves ->
            let
                next : Int
                next =
                    Game.wave game

                -- Whether the coming wave brings towers (a level may add
                -- only budget).
                newTowers : Bool
                newTowers =
                    Level.laterWave next (Game.level game)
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
                ++ ". Send units for wave "
                ++ String.fromInt next
                ++ ", then start it."

        Assault ->
            if Game.isStalled game then
                "Your units are spent and the keep still stands. Send more, or restart."

            else
                case Clock.speed clock of
                    Clock.Normal ->
                        "Assault in progress."

                    Clock.Double ->
                        "Assault in progress (2× speed)."

        Over Victory ->
            "Victory! The keep has fallen."

        Over Defeat ->
            "Defeat: the assault is spent and the keep still stands."


{-| A line for each kind of tower on the level, then gates and tar if it
has any, saying what each does.
-}
viewDefenders : Level -> Html Msg
viewDefenders level =
    let
        towerLine : Tower.TowerKind -> Maybe (Html Msg)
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

        line : String -> String -> Html Msg
        line name description =
            Html.li [] [ Html.text (name ++ ": " ++ description) ]
    in
    Html.div [ Html.Attributes.class "defenders" ]
        [ Html.span [] [ Html.text "Defenders:" ]
        , Html.ul []
            (List.filterMap towerLine Tower.all
                ++ (if List.isEmpty (Level.gates level) then
                        []

                    else
                        [ line "Gate" Level.gateDescription ]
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
                            ++ String.fromInt standing.hp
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
                        Just ("Gate (" ++ String.fromInt gate.hp ++ "/" ++ String.fromInt gate.maxHp ++ " HP): " ++ Level.gateDescription)

                    [] ->
                        Just "Gate: broken."

            else if List.member tile (Level.tarPits level) then
                Just ("Tar: " ++ Level.tarPitDescription)

            else
                Nothing


countOf : Int -> String -> String -> String
countOf n one many =
    if n == 1 then
        "1 " ++ one

    else
        String.fromInt n ++ " " ++ many


{-| Each standing gate's HP, if the level has gates at all.
-}
viewGates : Game -> Html Msg
viewGates game =
    if List.isEmpty (Level.gates (Game.level game)) then
        Html.text ""

    else
        Html.p [ Html.Attributes.class "stat" ]
            [ Html.text
                (case Game.gates game of
                    [] ->
                        "Gates: all broken"

                    standing ->
                        "Gates: "
                            ++ String.join ", "
                                (List.map (\gate -> String.fromInt gate.hp ++ " / " ++ String.fromInt gate.maxHp ++ " HP") standing)
                )
            ]


viewBattleCounts : Game -> Html Msg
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
unitButton : Game -> UnitKind -> UnitKind -> Html Msg
unitButton game selected kind =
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
        [ Html.Events.onClick (SelectUnitType kind)
        , Html.Attributes.attribute "aria-pressed"
            (if kind == selected then
                "true"

             else
                "false"
            )
        ]
        [ Html.text (stats.name ++ " (cost " ++ String.fromInt stats.cost ++ left ++ ")") ]


deployButton : UnitKind -> Game -> Lane -> Html Msg
deployButton selected game lane =
    Html.button
        [ Html.Events.onClick (DeployToLane lane)
        , Html.Attributes.disabled (not (Game.canDeploy selected game))
        ]
        [ Html.text ("Deploy to " ++ lane.name ++ " lane") ]


{-| Mouse position relative to the canvas, in CSS pixels, turned into a tile.
`offsetX`/`offsetY` are relative to the event's target element, which is the
canvas (it fills this wrapper exactly). The camera is the one `scene` draws
with in a window of this size.
-}
tileUnderMouse : Level -> Window -> Decoder (Maybe Tile)
tileUnderMouse level window =
    let
        viewport : Picking.Viewport
        viewport =
            Layout.boardViewport window
    in
    Decode.map2
        (\x y -> Picking.tileAt (Level.size level) (Render.Camera.forLevel level viewport) viewport (Point2d.pixels x y))
        (Decode.field "offsetX" Decode.float)
        (Decode.field "offsetY" Decode.float)


{-| A click on a lane tile deploys the selected unit there. Clicks anywhere
else produce no message at all.
-}
laneClick : Level -> Window -> Decoder Msg
laneClick level window =
    tileUnderMouse level window
        |> Decode.andThen
            (\tile ->
                case Maybe.andThen (Level.laneAt level) tile of
                    Just lane ->
                        Decode.succeed (DeployToLane lane)

                    Nothing ->
                        Decode.fail "not a lane tile"
            )


{-| The board, drawn with the lights `Scene3d.sunny` uses. It is built
with `Scene3d.custom` only to choose the antialiasing: on a high-DPI
screen the canvas draws at the screen's resolution (supersampling by the
pixel ratio, which also smooths edges) while keeping its size in CSS
pixels, so the mouse still works in CSS pixels; at 1x it multisamples,
as `sunny` does.
-}
scene : Model -> Session -> Html Msg
scene model session =
    let
        game : Game
        game =
            gameOf session

        upDirection : Direction3d.Direction3d WorldCoordinates
        upDirection =
            Direction3d.positiveZ

        scale : Float
        scale =
            Layout.drawingScale model.pixelRatio
    in
    Scene3d.custom
        { lights =
            Scene3d.threeLights
                (Light.directional (Light.castsShadows False)
                    { direction = Direction3d.xyZ (Angle.degrees 60) (Angle.degrees -50)
                    , intensity = Illuminance.lux 80000
                    , chromaticity = Light.sunlight
                    }
                )
                (Light.overhead { upDirection = upDirection, chromaticity = Light.skylight, intensity = Illuminance.lux 20000 })
                (Light.overhead { upDirection = Direction3d.reverse upDirection, chromaticity = Light.daylight, intensity = Illuminance.lux 15000 })
        , exposure = Scene3d.exposureValue 15
        , toneMapping = Scene3d.noToneMapping
        , whiteBalance = Light.daylight
        , antialiasing =
            if scale > 1 then
                Scene3d.supersampling scale

            else
                Scene3d.multisampling
        , dimensions = Layout.boardDimensions model.window
        , camera = Render.Camera.forLevel (Game.level game) (Layout.boardViewport model.window)
        , clipDepth = Length.meters 0.1
        , background = Scene3d.backgroundColor (Color.rgb255 29 31 36)
        , entities =
            Render.Board.entity (LevelInPlay.board session.play)
                :: Render.Structures.entity (Game.level game) (Game.towers game) (Game.gates game)
                :: Render.Board.hoverHighlight session.hoveredTile
                :: Scene3d.group (Render.Rings.entities (rangeRings game session.hoveredTile))
                :: Render.Board.outlines
                    (case session.hoveredTile of
                        Just tile ->
                            Game.spedUpBy tile game |> List.map .tile

                        Nothing ->
                            []
                    )
                :: battleEntities game
        }


{-| A tower's range ring: centred on its tile, as wide as its kind's
range (how far it shoots, or for a lookout how far its speed-up reaches).
-}
type alias Ring =
    { tile : Tile
    , kind : Tower.TowerKind
    , radius : Length.Length
    }


{-| Which towers' range rings to draw (the owner's choice in Phase 8):
every standing tower's while the player plans, before the assault and
between waves; during the battle and after the end, only the hovered
tower's. Rubble has none.
-}
rangeRings : Game -> Maybe Tile -> List Ring
rangeRings game hovered =
    let
        planning : Bool
        planning =
            case Game.status game of
                Planning ->
                    True

                BetweenWaves ->
                    True

                Assault ->
                    False

                Over _ ->
                    False
    in
    Game.towers game
        |> List.filter (\tower -> tower.condition /= Game.Destroyed && (planning || Just tower.tile == hovered))
        |> List.map (\tower -> { tile = tower.tile, kind = tower.kind, radius = (Tower.stats tower.kind).range })


{-| Units are drawn during the assault and frozen after the end; bolts only
while the assault runs. Nothing is on the field while planning. Health
bars (`Render.Bars`) go over whatever is hurt, units, towers and gates,
from the assault on; while planning nothing is hurt.
-}
battleEntities : Game -> List (Scene3d.Entity WorldCoordinates)
battleEntities game =
    case Game.status game of
        Assault ->
            Render.Units.entities (Game.units game) ++ Render.Shots.entities (Game.shots game) ++ Render.Bars.entities (Render.Bars.bars game)

        Planning ->
            stillEntities game

        BetweenWaves ->
            stillEntities game

        Over _ ->
            stillEntities game


stillEntities : Game -> List (Scene3d.Entity WorldCoordinates)
stillEntities game =
    Render.Units.entities (Game.units game) ++ Render.Bars.entities (Render.Bars.bars game)


main : Program Decode.Value Model Msg
main =
    Browser.element
        { init = init
        , update = update
        , view = view
        , subscriptions = subscriptions
        }
