port module Main exposing (Effect(..), Model, Msg(..), Screen(..), init, keyDecoder, main, startCampaign, telemetry, update, updateWithEffect, view, wantsAnimationFrames)

{-| The app: which screen the player is on, and what the screens share (the
campaign, the window, the frame-time readout). Each screen has its own
state, messages and update: `LevelSelect` for the list of levels,
`ArmoryScreen` for the armory, `Session` for a level being played. `Main` switches between them, and talks to the
page: ports, subscriptions, flags.
-}

import ArmoryScreen
import BoardView
import Browser
import Browser.Events
import Flags exposing (Flags)
import FrameReadout exposing (FrameReadout)
import Game exposing (Outcome(..), Progress(..), Status(..))
import Game.Campaign as Campaign exposing (Campaign)
import Game.Clock as Clock
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Html exposing (Html)
import Html.Attributes
import Hud
import Json.Decode as Decode exposing (Decoder)
import Json.Encode as Encode
import LevelSelect
import Random
import Render.Layout as Layout exposing (Window)
import SavedProgress
import Session exposing (Msg(..), Session)
import Telemetry exposing (Event, Prop(..))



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

  - `ChoosingLevel list`: the list of levels.
  - `InArmory seed`: the armory. It only keeps the random state the next
    level starts from; what is trained lives in the campaign.
  - `Playing session`: a level being played. Everything that only makes
    sense while playing lives in the session, so entering or leaving a
    level builds a fresh one and nothing stale can carry over.

-}
type Screen
    = ChoosingLevel LevelSelect.Model
    | InArmory Random.Seed
    | Playing Session


{-| What can happen. `OnList`, `InArmoryDo` and `OnLevel` wrap what a screen handles by
itself; the rest changes the screen or something the screens share.
-}
type Msg
    = ChooseLevel Level
    | ReturnToLevelSelect
    | OpenArmory
    | OnList LevelSelect.Msg
    | InArmoryDo ArmoryScreen.Msg
    | OnLevel Session.Msg
    | FrameElapsed Float
    | ToggleFrameTimeReadout
    | WindowResized Int Int


{-| What the page is asked to do after a message, besides hearing about it
(`telemetry`): save the progress. Whenever that changes (a first win, a better
result, or a reset), it goes to `main.js` through the `saveProgress` port to
be kept in `localStorage`. A value, not a `Cmd`, so tests can see it.
-}
type Effect
    = NoEffect
    | SaveProgress Campaign.Progress


{-| The page's first port (the owner approved it under hard rule 5, Phase 9):
`main.js` stores what it is given in `localStorage`.
-}
port saveProgress : Encode.Value -> Cmd msg


{-| The built-in campaign, on the list of levels, in the window `main.js`
measured. On the dev server a built-in level named by `testLevel` starts
being played at once, locked or not. Any other name is ignored.
-}
init : Decode.Value -> ( Model, Cmd Msg )
init json =
    let
        flags : Flags
        flags =
            Flags.decode json

        seed : Random.Seed
        seed =
            Random.initialSeed flags.seed

        campaignStart : Model
        campaignStart =
            startCampaign Levels.all seed
                |> (\model ->
                        { model
                            | window = flags.window
                            , pixelRatio = flags.pixelRatio
                            , devControls = flags.devControls
                            , campaign = Campaign.restore flags.savedProgress model.campaign
                        }
                   )
    in
    case List.filter (\level -> Just (Level.name level) == flags.testLevel) Levels.all of
        level :: _ ->
            ( { campaignStart | screen = Playing (Session.start (Campaign.upgrades campaignStart.campaign) level seed) }, Cmd.none )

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
    , screen = ChoosingLevel (LevelSelect.init seed)
    , frameReadout = FrameReadout.hidden
    , window = Layout.smallestWindow
    , pixelRatio = 1
    , devControls = False
    }



-- UPDATE


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    let
        ( updated, effect ) =
            updateWithEffect msg model
    in
    ( updated, Cmd.batch [ perform effect, Telemetry.send (telemetry msg model updated) ] )


{-| `update`, with what it asks of the page as a value tests can check.
Progress is saved whenever it changes, and only then.
-}
updateWithEffect : Msg -> Model -> ( Model, Effect )
updateWithEffect msg model =
    let
        updated : Model
        updated =
            recordVictory (updateModel msg model)

        progress : Campaign.Progress
        progress =
            Campaign.progress updated.campaign
    in
    if progress /= Campaign.progress model.campaign then
        ( updated, SaveProgress progress )

    else
        ( updated, NoEffect )


perform : Effect -> Cmd Msg
perform effect =
    case effect of
        NoEffect ->
            Cmd.none

        SaveProgress progress ->
            saveProgress (SavedProgress.encode progress)


{-| If the level being played has just been won, note it in the campaign,
and how well it went. Recording a victory twice changes nothing, so this can run after every message.
-}
recordVictory : Model -> Model
recordVictory model =
    case model.screen of
        Playing session ->
            case Game.status (Session.game session) of
                Over Victory ->
                    { model
                        | campaign =
                            model.campaign
                                |> Campaign.recordWin (Game.level (Session.game session))
                                |> Campaign.recordBest (Game.level (Session.game session))
                                    { budgetLeft = Game.savings (Session.game session), survivors = Game.survivors (Session.game session) }
                    }

                Over Defeat ->
                    model

                Planning ->
                    model

                BetweenWaves ->
                    model

                Assault _ ->
                    model

        ChoosingLevel _ ->
            model

        InArmory _ ->
            model


updateModel : Msg -> Model -> Model
updateModel msg model =
    case ( msg, model.screen ) of
        ( ChooseLevel level, ChoosingLevel list ) ->
            chooseLevel level list.seed model

        ( ChooseLevel level, Playing session ) ->
            -- "Next level" after a victory. The new game continues from the
            -- current game's random state, so replays roll differently.
            chooseLevel level (Game.seed (Session.game session)) model

        ( ReturnToLevelSelect, Playing session ) ->
            { model | screen = ChoosingLevel (LevelSelect.init (Game.seed (Session.game session))) }

        ( ReturnToLevelSelect, InArmory seed ) ->
            { model | screen = ChoosingLevel (LevelSelect.init seed) }

        ( OpenArmory, ChoosingLevel list ) ->
            { model | screen = InArmory list.seed }

        ( OpenArmory, Playing session ) ->
            -- Only once the game is over: opening it mid-assault would drop
            -- the assault.
            case Game.status (Session.game session) of
                Over _ ->
                    { model | screen = InArmory (Game.seed (Session.game session)) }

                Planning ->
                    model

                BetweenWaves ->
                    model

                Assault _ ->
                    model

        ( InArmoryDo armoryMsg, InArmory _ ) ->
            { model | campaign = ArmoryScreen.update armoryMsg model.campaign }

        ( OnList listMsg, ChoosingLevel list ) ->
            let
                ( changed, campaign ) =
                    LevelSelect.update listMsg model.campaign list
            in
            { model | screen = ChoosingLevel changed, campaign = campaign }

        ( OnLevel levelMsg, Playing session ) ->
            { model | screen = Playing (Session.update levelMsg session) }

        ( FrameElapsed deltaMs, Playing session ) ->
            { model
                | screen = Playing (Session.advance deltaMs session)
                , frameReadout = FrameReadout.record deltaMs model.frameReadout
            }

        ( ToggleFrameTimeReadout, Playing _ ) ->
            { model | frameReadout = FrameReadout.toggle model.frameReadout }

        ( WindowResized width height, ChoosingLevel _ ) ->
            { model | window = { width = width, height = height } }

        ( WindowResized width height, InArmory _ ) ->
            { model | window = { width = width, height = height } }

        ( WindowResized width height, Playing session ) ->
            { model
                | window = { width = width, height = height }
                , screen = Playing (Session.forgetHover session)
            }

        -- The rest belong to the screen the player isn't on: a frame or a
        -- click that arrives just after leaving it, or a key it doesn't use.
        ( ReturnToLevelSelect, ChoosingLevel _ ) ->
            model

        ( OnList _, Playing _ ) ->
            model

        ( OnLevel _, ChoosingLevel _ ) ->
            model

        ( FrameElapsed _, ChoosingLevel _ ) ->
            model

        ( ToggleFrameTimeReadout, ChoosingLevel _ ) ->
            model

        ( ChooseLevel _, InArmory _ ) ->
            model

        ( OpenArmory, InArmory _ ) ->
            model

        ( OnList _, InArmory _ ) ->
            model

        ( InArmoryDo _, ChoosingLevel _ ) ->
            model

        ( InArmoryDo _, Playing _ ) ->
            model

        ( OnLevel _, InArmory _ ) ->
            model

        ( FrameElapsed _, InArmory _ ) ->
            model

        ( ToggleFrameTimeReadout, InArmory _ ) ->
            model


{-| Start playing a level from the list or from "Next level", if the
campaign has unlocked it, from the random state `seed`.
-}
chooseLevel : Level -> Random.Seed -> Model -> Model
chooseLevel level seed model =
    if Campaign.canPlay level model.campaign then
        { model | screen = Playing (Session.start (Campaign.upgrades model.campaign) level seed) }

    else
        model



-- TELEMETRY


{-| What the player just did, and how a level ended, as events for Rastro
(`Telemetry`), from the message and the model before and after it.

Player actions are sent when they did something: a locked level, or a
pause while planning, changes nothing and sends nothing. Orders, take-backs
and commands are sent either way, with `accepted` saying whether they were
paid for, because a refused order is the player trying something. A level
is won or lost by the frame that ends it, so the outcome is found by
comparing the game's status before and after, whatever the message.

Frames, pointing at tiles, resizing, the tab and the frame-time readout
send nothing: they are not decisions, and frames come sixty a second.

Every event on a level carries its name as `level`, so each can be read
on its own.

-}
telemetry : Msg -> Model -> Model -> List Event
telemetry msg before after =
    let
        whilePlaying : (Session -> Session -> List Event) -> List Event
        whilePlaying events =
            case ( before.screen, after.screen ) of
                ( Playing session, Playing sessionAfter ) ->
                    events session sessionAfter

                ( ChoosingLevel _, _ ) ->
                    []

                ( Playing _, ChoosingLevel _ ) ->
                    []

                ( Playing _, InArmory _ ) ->
                    []

                ( InArmory _, _ ) ->
                    []
    in
    case msg of
        ChooseLevel _ ->
            case ( before.screen, after.screen ) of
                ( ChoosingLevel _, Playing session ) ->
                    [ started "list" session ]

                ( Playing session, Playing sessionAfter ) ->
                    if levelName sessionAfter /= levelName session then
                        [ started "next" sessionAfter ]

                    else
                        []

                ( _, ChoosingLevel _ ) ->
                    []

                ( InArmory _, _ ) ->
                    []

                ( _, InArmory _ ) ->
                    []

        OpenArmory ->
            case ( before.screen, after.screen ) of
                ( ChoosingLevel _, InArmory _ ) ->
                    [ Event "armory.opened" [ ( "renown_left", Whole (Campaign.renown after.campaign).left ) ] ]

                ( Playing session, InArmory _ ) ->
                    [ Session.left session, Event "armory.opened" [ ( "renown_left", Whole (Campaign.renown after.campaign).left ) ] ]

                ( InArmory _, _ ) ->
                    []

                ( _, ChoosingLevel _ ) ->
                    []

                ( _, Playing _ ) ->
                    []

        InArmoryDo armoryMsg ->
            ArmoryScreen.telemetry armoryMsg before.campaign after.campaign

        ReturnToLevelSelect ->
            case before.screen of
                Playing session ->
                    [ Session.left session ]

                ChoosingLevel _ ->
                    []

                InArmory _ ->
                    []

        OnList listMsg ->
            case ( before.screen, after.screen ) of
                ( ChoosingLevel list, ChoosingLevel listAfter ) ->
                    LevelSelect.telemetry listMsg ( list, before.campaign ) ( listAfter, after.campaign )

                ( Playing _, _ ) ->
                    []

                ( ChoosingLevel _, Playing _ ) ->
                    []

                ( ChoosingLevel _, InArmory _ ) ->
                    []

                ( InArmory _, _ ) ->
                    []

        OnLevel levelMsg ->
            whilePlaying (\session sessionAfter -> Session.telemetry levelMsg session sessionAfter ++ Session.outcome session sessionAfter)

        FrameElapsed _ ->
            whilePlaying Session.outcome

        ToggleFrameTimeReadout ->
            []

        WindowResized _ _ ->
            []


{-| `level.started`, from the list or by "Next level".
-}
started : String -> Session -> Event
started from session =
    Event "level.started" [ ( "level", Text (levelName session) ), ( "from", Text from ) ]


levelName : Session -> String
levelName session =
    Level.name (Game.level (Session.game session))



-- SUBSCRIPTIONS


subscriptions : Model -> Sub Msg
subscriptions model =
    Sub.batch
        [ Browser.Events.onVisibilityChange (OnLevel << TabVisibilityChanged)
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
                && ((Game.status (Session.game session) == Assault Running)
                        || FrameReadout.isShown model.frameReadout
                   )

        ChoosingLevel _ ->
            False

        InArmory _ ->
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
                [ Hud.title, LevelSelect.view { chooseLevel = ChooseLevel, openArmory = OpenArmory, toSelf = OnList } list model.campaign ]

        InArmory _ ->
            Html.main_ [ Html.Attributes.class "layout" ]
                [ Hud.title, ArmoryScreen.view { returnToLevelSelect = ReturnToLevelSelect, toSelf = InArmoryDo } model.campaign ]

        Playing session ->
            -- The HUD in a side panel and the board filling the rest of
            -- the window, or, in a window taller than it is wide, the
            -- board across the top and the HUD below (Render.Layout).
            Html.main_
                [ Html.Attributes.class "playing"
                , Html.Attributes.classList
                    [ ( "board-above"
                      , case Layout.arrangement model.window of
                            Layout.BoardAbove _ ->
                                True

                            Layout.PanelBeside _ ->
                                False
                      )
                    ]
                ]
                [ viewHud model session
                , BoardView.view model session |> Html.map OnLevel
                ]


{-| The side panel. Most of its buttons are for the level being played
(`OnLevel`); the others leave it or are about the app.
-}
viewHud : Model -> Session -> Html Msg
viewHud model session =
    Hud.view
        { selectUnitType = OnLevel << SelectUnitType
        , deployToLane = OnLevel << DeployToLane
        , startAssault = OnLevel StartAssault
        , pause = OnLevel PauseGame
        , resume = OnLevel ResumeGame
        , changeSpeed = OnLevel << ChangeSpeed
        , restart = OnLevel RestartGame
        , returnToLevelSelect = ReturnToLevelSelect
        , openArmory = OpenArmory
        , chooseLevel = ChooseLevel
        , toggleFrameTimeReadout = ToggleFrameTimeReadout
        , aimCommand = OnLevel << AimCommand
        , takeBackOrder = \place order -> OnLevel (TakeBackOrder place order)
        , holdEntry = OnLevel << HoldEntry
        , openEntry = OnLevel << OpenEntry
        , chargeEntry = OnLevel << ChargeEntry
        , markTower = OnLevel << MarkTower
        }
        { game = Session.game session
        , clock = session.clock
        , unitChoice = session.unitChoice
        , hoveredTile = session.hoveredTile
        , campaign = model.campaign
        , devControls = model.devControls
        , frameReadout = model.frameReadout
        , aim = session.aim
        , arrangement = Layout.arrangement model.window
        }


main : Program Decode.Value Model Msg
main =
    Browser.element
        { init = init
        , update = update
        , view = view
        , subscriptions = subscriptions
        }
