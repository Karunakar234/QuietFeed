// The iPhone app's 28 platforms: name, what each is for, category and accent.
// names: what the platform's own app is called on the TV; the installed app is found by these first.
// apps: known Samsung ids, tried when the name isn't found. web: opened in the TV's browser if there is no app.
var QF = window.QF || {};
QF.platforms = [
  {"id": "instagram", "name": "Instagram", "about": "Photos & videos", "category": "social", "accent": "217,69,240", "names": ["Instagram"], "apps": [], "web": "https://www.instagram.com/"},
  {"id": "youtube", "name": "YouTube", "about": "Videos & channels", "category": "video", "accent": "255,0,51", "names": ["YouTube"], "apps": ["9Ur5IzDKqV.TizenYouTube", "111299001912"]},
  {"id": "youtube_music", "name": "YouTube Music", "about": "Music, mixes & radio", "category": "music", "accent": "255,23,69", "names": ["YouTube Music"], "apps": []},
  {"id": "netflix", "name": "Netflix", "about": "Movies • Series", "category": "streaming", "accent": "230,10,20", "names": ["Netflix"], "apps": ["org.tizen.netflix-app", "3201907018807", "11101200001"]},
  {"id": "amazon_prime", "name": "Prime Video", "about": "Movies • Series", "category": "streaming", "accent": "26,168,240", "names": ["Prime Video", "Amazon Prime Video", "Prime"], "apps": ["3201910019365", "3201512006785"]},
  {"id": "spotify", "name": "Spotify", "about": "Music & podcasts", "category": "music", "accent": "31,214,97", "names": ["Spotify"], "apps": ["3201606009684"]},
  {"id": "hbo_max", "name": "HBO Max", "about": "HBO • Max Originals", "category": "streaming", "accent": "122,79,242", "names": ["HBO Max", "Max"], "apps": ["3202301029760"]},
  {"id": "disney_plus", "name": "Disney+", "about": "Disney • Marvel", "category": "streaming", "accent": "51,122,255", "names": ["Disney+", "Disney Plus"], "apps": ["3201901017640", "3202009021709", "3202204027038"]},
  {"id": "hulu", "name": "Hulu", "about": "Shows • Movies", "category": "streaming", "accent": "28,230,102", "names": ["Hulu"], "apps": ["3201601007625"]},
  {"id": "paramount_plus", "name": "Paramount+", "about": "Movies • Live TV", "category": "streaming", "accent": "41,122,245", "names": ["Paramount+", "Paramount Plus"], "apps": ["3201710014981", "3202110025305"]},
  {"id": "peacock", "name": "Peacock", "about": "Shows • Sports", "category": "streaming", "accent": "247,179,36", "names": ["Peacock", "Peacock TV"], "apps": ["3202006020991"]},
  {"id": "aha", "name": "aha", "about": "Telugu • Tamil", "category": "indian", "accent": "255,102,0", "names": ["aha", "aha video"], "apps": []},
  {"id": "etv_win", "name": "ETV Win", "about": "Telugu movies • Shows", "category": "indian", "accent": "237,28,36", "names": ["ETV Win", "ETVWin"], "apps": []},
  {"id": "sun_nxt", "name": "Sun NXT", "about": "South Indian • Live TV", "category": "indian", "accent": "255,140,13", "names": ["Sun NXT", "SunNXT"], "apps": []},
  {"id": "apple_tv", "name": "Apple TV", "about": "Movies • Originals", "category": "streaming", "accent": "130,138,160", "names": ["Apple TV"], "apps": ["3201807016597"]},
  {"id": "tubi", "name": "Tubi", "about": "Free movies • TV", "category": "video", "accent": "255,214,26", "names": ["Tubi"], "apps": ["3201504001965"]},
  {"id": "pluto_tv", "name": "Pluto TV", "about": "Free live TV", "category": "live", "accent": "250,217,26", "names": ["Pluto TV", "Pluto"], "apps": ["3201808016802"]},
  {"id": "zee5", "name": "ZEE5", "about": "Movies • Shows", "category": "indian", "accent": "130,41,219", "names": ["ZEE5"], "apps": ["3201810017104"]},
  {"id": "pandora", "name": "Pandora", "about": "Music & radio", "category": "music", "accent": "54,102,255", "names": ["Pandora"], "apps": []},
  {"id": "amazon_music", "name": "Amazon Music", "about": "Music & radio", "category": "music", "accent": "38,217,217", "names": ["Amazon Music"], "apps": ["3201710014874"]},
  {"id": "twitch", "name": "Twitch", "about": "Live streams", "category": "live", "accent": "145,69,255", "names": ["Twitch"], "apps": ["3202203026841"]},
  {"id": "crunchyroll", "name": "Crunchyroll", "about": "Anime", "category": "streaming", "accent": "245,117,33", "names": ["Crunchyroll", "Crunchyroll: Anime"], "apps": ["3202302030097"]},
  {"id": "facebook", "name": "Facebook", "about": "Friends & videos", "category": "social", "accent": "23,120,242", "names": ["Facebook"], "apps": [], "web": "https://www.facebook.com/"},
  {"id": "x", "name": "X", "about": "Posts & news", "category": "social", "accent": "110,118,140", "names": ["X"], "apps": [], "web": "https://x.com/"},
  {"id": "reddit", "name": "Reddit", "about": "Communities & discussions", "category": "social", "accent": "255,69,0", "names": ["Reddit"], "apps": [], "web": "https://www.reddit.com/"},
  {"id": "threads", "name": "Threads", "about": "Conversations", "category": "social", "accent": "110,118,140", "names": ["Threads"], "apps": [], "web": "https://www.threads.com/"},
  {"id": "tiktok", "name": "TikTok", "about": "Short videos", "category": "social", "accent": "255,43,102", "names": ["TikTok"], "apps": ["3202008021577"], "web": "https://www.tiktok.com/"},
  {"id": "linkedin", "name": "LinkedIn", "about": "Jobs & network", "category": "social", "accent": "10,102,194", "names": ["LinkedIn"], "apps": [], "web": "https://www.linkedin.com/"}
];
QF.categories = [
  ['social', 'Social', 'people'], ['video', 'Video', 'playRect'], ['live', 'Live', 'live'],
  ['streaming', 'Streaming', 'tv'], ['indian', 'Indian', 'film'], ['music', 'Music', 'music']
];
QF.channels = [['all', 'For you', 'sparkle'], ['watch', 'Watch', 'playRect'], ['listen', 'Listen', 'headphones'], ['social', 'Social', 'people']];
QF.platform = function (id) { return QF.platforms.filter(function (p) { return p.id === id; })[0]; };
QF.inChannel = function (channel, p) {
  var own = p.category === 'music' ? 'listen' : p.category === 'social' ? 'social' : 'watch';
  return channel === 'all' || channel === own;
};
