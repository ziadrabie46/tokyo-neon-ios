extends Node
# Ads autoload (Android only). A bottom banner from AdMob, shown while you play and hidden in menus / cut-scenes.
# Everything here is a safe no-op on web, desktop, iOS and in dev runs (the AdMob plugin only exists in Android builds).
#
# IDs: the real ones are AdMob's "ca-app-pub-<publisher>/<unit>" values. While LIVE is false the official Google
# test banner is used, so tapping it never counts as an invalid click on the real account. Flip LIVE to true only for
# the build you upload to Play Console (see README "Ads").

const LIVE := false

const BANNER_TEST := "ca-app-pub-3940256099942544/6300978111"        # Google's public test banner (Android)
const INTER_TEST := "ca-app-pub-3940256099942544/1033173712"
const INTER_LIVE := "ca-app-pub-2537561385253096/7713352258"
const REWARD_TEST := "ca-app-pub-3940256099942544/5224354917"
const REWARD_LIVE := "ca-app-pub-2537561385253096/7232784761"
const OPEN_TEST := "ca-app-pub-3940256099942544/9257395921"
const OPEN_LIVE := "ca-app-pub-2537561385253096/9708960207"
const BANNER_LIVE := "ca-app-pub-2537561385253096/7370892274"        # Tokyo Neon banner

var banner:AdView
var ready_ads:=false
var want:=false          # the game wants the banner visible right now
var shown:=false
var failed_t:=0.0
var inter:InterstitialAd
var inter_loading:=false
var last_inter:=-9999.0   # msec of the last interstitial
var missions_since:=0
var opn:AppOpenAd
var opn_loading:=false
var left_at:=0.0
var rew:RewardedAd
var rew_loading:=false

func supported()->bool:
	return OS.get_name()=="Android" and Engine.has_singleton("PoingGodotAdMob")

func _ready():
	if not supported(): return
	var cfg:=RequestConfiguration.new()
	cfg.max_ad_content_rating=RequestConfiguration.MAX_AD_CONTENT_RATING_T    # teen: this game has weapons and violence
	cfg.tag_for_child_directed_treatment=RequestConfiguration.TagForChildDirectedTreatment.FALSE
	cfg.tag_for_under_age_of_consent=RequestConfiguration.TagForUnderAgeOfConsent.FALSE
	MobileAds.set_request_configuration(cfg)
	var cb:=OnInitializationCompleteListener.new()
	cb.on_initialization_complete=func(_status:InitializationStatus):
		ready_ads=true
		_make_banner()
		_load_inter()
		_load_rew()
		_load_open()
	MobileAds.initialize(cb)

func _make_banner():
	if banner: return
	banner=AdView.new(BANNER_LIVE if LIVE else BANNER_TEST,AdSize.BANNER,AdPosition.BOTTOM)
	banner.ad_listener.on_ad_failed_to_load=func(_e:LoadAdError): failed_t=30.0
	banner.ad_listener.on_ad_loaded=func(): failed_t=0.0;_apply()
	banner.load_ad(AdRequest.new())
	banner.hide();shown=false

# main.gd calls this every frame with whether a banner is OK right now
func set_wanted(v:bool):
	if v==want: return
	want=v;_apply()

func _apply():
	if not banner or not ready_ads: return
	if want and not shown: banner.show();shown=true
	elif not want and shown: banner.hide();shown=false

func _process(dt:float):
	# retry a failed load after a pause
	if failed_t>0.0:
		failed_t-=dt
		if failed_t<=0.0 and banner: banner.load_ad(AdRequest.new())

# interstitial: loaded in the background, shown only between missions (never mid-action),
# at most every 2nd finished mission and never more than once per 4 minutes
func _load_inter():
	if inter or inter_loading or not ready_ads: return
	inter_loading=true
	var cb:=InterstitialAdLoadCallback.new()
	cb.on_ad_loaded=func(ad:InterstitialAd):
		inter_loading=false
		inter=ad
		inter.full_screen_content_callback.on_ad_dismissed_full_screen_content=func(): inter=null;_load_inter()
		inter.full_screen_content_callback.on_ad_failed_to_show_full_screen_content=func(_e:AdError): inter=null;_load_inter()
	cb.on_ad_failed_to_load=func(_e:LoadAdError):
		inter_loading=false
		await get_tree().create_timer(60.0).timeout
		_load_inter()
	InterstitialAdLoader.new().load(INTER_LIVE if LIVE else INTER_TEST,AdRequest.new(),cb)

# main.gd calls this when a mission ends; ok=false if the player is busy
func mission_done(ok:bool):
	if not supported() or not ok: return
	missions_since+=1
	if missions_since<2 or not inter: return
	if Time.get_ticks_msec()-last_inter<240000: return
	missions_since=0;last_inter=Time.get_ticks_msec()
	inter.show()

# rewarded: the player chooses to watch (phone app "هدية"); reward is granted only when earned
func _load_rew():
	if rew or rew_loading or not ready_ads: return
	rew_loading=true
	var cb:=RewardedAdLoadCallback.new()
	cb.on_ad_loaded=func(ad:RewardedAd):
		rew_loading=false
		rew=ad
	cb.on_ad_failed_to_load=func(_e:LoadAdError):
		rew_loading=false
		await get_tree().create_timer(60.0).timeout
		_load_rew()
	RewardedAdLoader.new().load(REWARD_LIVE if LIVE else REWARD_TEST,AdRequest.new(),cb)

func rewarded_ready()->bool: return supported() and rew!=null

func show_rewarded(on_reward:Callable):
	if not rew: return
	var ad:=rew;rew=null
	ad.full_screen_content_callback.on_ad_dismissed_full_screen_content=func(): _load_rew()
	ad.full_screen_content_callback.on_ad_failed_to_show_full_screen_content=func(_e:AdError): _load_rew()
	var l:=OnUserEarnedRewardListener.new()
	l.on_user_earned_reward=func(_i:RewardedItem): on_reward.call()
	ad.show(l)

# app-open ad: only when the player comes BACK to the game after >=60 s away
# (never on a cold start), at most once per 4 minutes, never during a story dialog
func _load_open():
	if opn or opn_loading or not ready_ads: return
	opn_loading=true
	var cb:=AppOpenAdLoadCallback.new()
	cb.on_ad_loaded=func(ad:AppOpenAd):
		opn_loading=false
		opn=ad
	cb.on_ad_failed_to_load=func(_e:LoadAdError):
		opn_loading=false
		await get_tree().create_timer(60.0).timeout
		_load_open()
	AppOpenAdLoader.new().load(OPEN_LIVE if LIVE else OPEN_TEST,AdRequest.new(),cb)

func _notification(what:int):
	if not supported(): return
	if what==NOTIFICATION_APPLICATION_PAUSED: left_at=Time.get_ticks_msec()
	elif what==NOTIFICATION_APPLICATION_RESUMED:
		var now:=Time.get_ticks_msec()
		if left_at>0.0 and now-left_at>=60000.0 and opn and now-last_inter>=240000.0 and want:
			var ad:=opn;opn=null;last_inter=now
			ad.full_screen_content_callback.on_ad_dismissed_full_screen_content=func(): _load_open()
			ad.full_screen_content_callback.on_ad_failed_to_show_full_screen_content=func(_e:AdError): _load_open()
			ad.show()
		elif not opn: _load_open()
