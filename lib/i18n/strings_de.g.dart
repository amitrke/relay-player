///
/// Generated file. Do not edit.
///
// coverage:ignore-file
// ignore_for_file: type=lint, unused_import
// dart format off

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:slang/generated.dart';
import 'strings.g.dart';

// Path: <root>
class TranslationsDe extends Translations with BaseTranslations<AppLocale, Translations> {
	/// You can call this constructor and build your own translation instance of this locale.
	/// Constructing via the enum [AppLocale.build] is preferred.
	TranslationsDe({Map<String, Node>? overrides, PluralResolver? cardinalResolver, PluralResolver? ordinalResolver, TranslationMetadata<AppLocale, Translations>? meta})
		: assert(overrides == null, 'Set "translation_overrides: true" in order to enable this feature.'),
		  _meta = meta ?? TranslationMetadata(
		    locale: AppLocale.de,
		    overrides: overrides ?? {},
		    cardinalResolver: cardinalResolver,
		    ordinalResolver: ordinalResolver,
		  ),
		  super(cardinalResolver: cardinalResolver, ordinalResolver: ordinalResolver) {
		_meta.setFlatMapFunction(_flatMapFunction);
	}

	/// Metadata for the translations of <de>.
	final TranslationMetadata<AppLocale, Translations> _meta;
	@override TranslationMetadata<AppLocale, Translations> get $meta => _meta;

	/// Access flat map
	@override dynamic operator[](String key) => _meta.getTranslation(key) ?? super[key];

	late final TranslationsDe _root = this; // ignore: unused_field

	@override 
	TranslationsDe $copyWith({TranslationMetadata<AppLocale, Translations>? meta}) => TranslationsDe(meta: meta ?? this.$meta);

	// Translations
	@override late final _Translations$common$de common = _Translations$common$de._(_root);
	@override late final _Translations$player$de player = _Translations$player$de._(_root);
	@override Map<String, String> get languages => {
		'en': 'Englisch',
		'es': 'Spanisch',
		'fr': 'Französisch',
		'de': 'Deutsch',
		'it': 'Italienisch',
		'pt': 'Portugiesisch',
		'nl': 'Niederländisch',
		'sv': 'Schwedisch',
		'no': 'Norwegisch',
		'da': 'Dänisch',
		'fi': 'Finnisch',
		'pl': 'Polnisch',
		'cs': 'Tschechisch',
		'hu': 'Ungarisch',
		'ro': 'Rumänisch',
		'el': 'Griechisch',
		'ru': 'Russisch',
		'uk': 'Ukrainisch',
		'tr': 'Türkisch',
		'ar': 'Arabisch',
		'he': 'Hebräisch',
		'hi': 'Hindi',
		'bn': 'Bengalisch',
		'pa': 'Panjabi',
		'ta': 'Tamil',
		'te': 'Telugu',
		'ur': 'Urdu',
		'th': 'Thailändisch',
		'vi': 'Vietnamesisch',
		'id': 'Indonesisch',
		'zh': 'Chinesisch',
		'ja': 'Japanisch',
		'ko': 'Koreanisch',
	};
	@override late final _Translations$subtitleSize$de subtitleSize = _Translations$subtitleSize$de._(_root);
	@override late final _Translations$units$de units = _Translations$units$de._(_root);
	@override late final _Translations$downloads$de downloads = _Translations$downloads$de._(_root);
	@override late final _Translations$watchActions$de watchActions = _Translations$watchActions$de._(_root);
	@override late final _Translations$show$de show = _Translations$show$de._(_root);
	@override late final _Translations$shell$de shell = _Translations$shell$de._(_root);
	@override late final _Translations$resume$de resume = _Translations$resume$de._(_root);
	@override late final _Translations$library$de library = _Translations$library$de._(_root);
	@override late final _Translations$liveTv$de liveTv = _Translations$liveTv$de._(_root);
	@override late final _Translations$ai$de ai = _Translations$ai$de._(_root);
	@override late final _Translations$search$de search = _Translations$search$de._(_root);
	@override late final _Translations$whatsOn$de whatsOn = _Translations$whatsOn$de._(_root);
	@override late final _Translations$settings$de settings = _Translations$settings$de._(_root);
	@override late final _Translations$onboarding$de onboarding = _Translations$onboarding$de._(_root);
	@override late final _Translations$addSource$de addSource = _Translations$addSource$de._(_root);
	@override late final _Translations$plex$de plex = _Translations$plex$de._(_root);
	@override late final _Translations$local$de local = _Translations$local$de._(_root);
	@override late final _Translations$smb$de smb = _Translations$smb$de._(_root);
	@override late final _Translations$xtream$de xtream = _Translations$xtream$de._(_root);
	@override late final _Translations$transfer$de transfer = _Translations$transfer$de._(_root);
	@override late final _Translations$mediaBrowser$de mediaBrowser = _Translations$mediaBrowser$de._(_root);
	@override late final _Translations$trackers$de trackers = _Translations$trackers$de._(_root);
	@override late final _Translations$seerr$de seerr = _Translations$seerr$de._(_root);
	@override late final _Translations$film$de film = _Translations$film$de._(_root);
	@override late final _Translations$errors$de errors = _Translations$errors$de._(_root);
}

// Path: common
class _Translations$common$de extends Translations$common$en {
	_Translations$common$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get back => 'Zurück';
	@override String get tryAgain => 'Erneut versuchen';
	@override String get cancel => 'Abbrechen';
	@override String get noDrm => 'Kein DRM. Geschützte kommerzielle Kataloge wie Netflix oder Disney+ können nicht abgespielt werden.';
}

// Path: player
class _Translations$player$de extends Translations$player$en {
	_Translations$player$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get shareGone => 'Diese Freigabe ist nicht mehr eingerichtet.';
	@override String get shareFileGone => 'Diese Datei liegt nicht mehr auf der Freigabe.';
	@override String get deviceFileGone => 'Diese Datei ist nicht mehr auf diesem Gerät.';
	@override String get lineGone => 'Dieses Abo ist nicht mehr eingerichtet.';
	@override String get untitledVideo => 'Video';
	@override String get untitledEpisode => 'Folge';
	@override String get untitledFilm => 'Film';
	@override String get untitledLive => 'Live';
	@override String get channelFroze => 'Dieser Sender ist stehen geblieben und nicht zurückgekommen.';
	@override String get channelNotResponding => 'Dieser Sender antwortet nicht. Anbieter listen oft Sender, die gerade nicht senden. Versuche einen anderen oder denselben noch einmal.';
	@override String get didNotStart => 'Die Wiedergabe ist nicht gestartet. Der Server ist vielleicht ausgelastet, oder die Datei muss transkodiert werden, was noch nicht unterstützt wird.';
	@override String get released => 'Angehalten, während die App im Hintergrund war, damit die Verbindung für andere Geräte frei ist.';
	@override String get rejoin => 'Wieder einsteigen';
	@override String get live => 'LIVE';
	@override String nextAt({required Object title, required Object time}) => 'Danach: ${title} um ${time}';
	@override String skipBack({required Object seconds}) => '${seconds} Sekunden zurück';
	@override String skipForward({required Object seconds}) => '${seconds} Sekunden vor';
	@override String get pause => 'Pause';
	@override String get play => 'Abspielen';
	@override String get tracks => 'Audio und Untertitel';
	@override String get audio => 'Audio';
	@override String get subtitles => 'Untertitel';
	@override String get off => 'Aus';
	@override String trackNumber({required Object n}) => 'Spur ${n}';
	@override late final _Translations$player$upNext$de upNext = _Translations$player$upNext$de._(_root);
	@override late final _Translations$player$stats$de stats = _Translations$player$stats$de._(_root);
}

// Path: subtitleSize
class _Translations$subtitleSize$de extends Translations$subtitleSize$en {
	_Translations$subtitleSize$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get small => 'Klein';
	@override String get medium => 'Mittel';
	@override String get large => 'Groß';
}

// Path: units
class _Translations$units$de extends Translations$units$en {
	_Translations$units$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String minutes({required Object m}) => '${m} Min.';
	@override String hours({required Object h}) => '${h} Std.';
	@override String hoursMinutes({required Object h, required Object m}) => '${h} Std. ${m} Min.';
	@override String minutesLeft({required Object m}) => 'Noch ${m} Min.';
	@override String seconds({required Object s}) => '${s} s';
}

// Path: downloads
class _Translations$downloads$de extends Translations$downloads$en {
	_Translations$downloads$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get empty => 'Noch nichts heruntergeladen. Halte einen Film oder eine Folge aus deiner Plex-Mediathek gedrückt und wähle Herunterladen, dann schau es hier ohne Netz.';
	@override String get title => 'Downloads';
	@override String summary({required num n, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Eintrag · ${size} auf diesem Gerät',
		other: '${n} Einträge · ${size} auf diesem Gerät',
	);
	@override String pendingWatches({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '1 Wiedergabe von hier wartet darauf, an Plex gesendet zu werden.',
		other: '${n} Wiedergaben von hier warten darauf, an Plex gesendet zu werden.',
	);
	@override String get foregroundOnly => 'Downloads laufen weiter, solange die App geöffnet ist. Beim Schließen werden sie pausiert, und nichts bereits Gespeichertes geht verloren.';
	@override String downloadingBytes({required Object received}) => 'Wird heruntergeladen, ${received}';
	@override String downloadingPercent({required Object percent, required Object received, required Object total}) => 'Wird heruntergeladen: ${percent} % · ${received} von ${total}';
	@override String get queued => 'Wartet, bis es an der Reihe ist';
	@override String get paused => 'Pausiert';
	@override String pausedAt({required Object percent}) => 'Bei ${percent} % pausiert · zum Fortsetzen auswählen';
	@override String failed({required Object error}) => '${error} Zum erneuten Versuchen auswählen.';
	@override String get failedUnknown => 'Es wurde nicht fertig.';
	@override String get deleteTitle => 'Diesen Download löschen?';
	@override String get cancelTitle => 'Diesen Download abbrechen?';
	@override String removeBody({required Object title}) => '„${title}“ wird von diesem Gerät entfernt. Auf deinem Plex-Server bleibt es erhalten.';
	@override String removeBodyFreeing({required Object title, required Object size}) => '„${title}“ wird von diesem Gerät entfernt, dadurch werden ${size} frei. Auf deinem Plex-Server bleibt es erhalten.';
	@override String get keepIt => 'Behalten';
	@override String get delete => 'Löschen';
	@override late final _Translations$downloads$errors$de errors = _Translations$downloads$errors$de._(_root);
	@override late final _Translations$downloads$rule$de rule = _Translations$downloads$rule$de._(_root);
}

// Path: watchActions
class _Translations$watchActions$de extends Translations$watchActions$en {
	_Translations$watchActions$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get everyEpisode => ' (alle Folgen)';
	@override String markWatched({required Object scope}) => 'Als gesehen markieren${scope}';
	@override String markUnwatched({required Object scope}) => 'Als ungesehen markieren${scope}';
	@override String get download => 'Auf dieses Gerät herunterladen';
	@override String get deleteDownload => 'Download löschen';
	@override String get cancelDownload => 'Download abbrechen';
	@override String get removeFavourite => 'Aus Favoriten entfernen';
	@override String get addFavourite => 'Zu Favoriten hinzufügen';
	@override String get removeResume => 'Aus Weiterschauen entfernen';
	@override String get downloading => 'Wird heruntergeladen. Siehe Tab Downloads.';
	@override String get markedOffline => 'Hier als gesehen markiert. Plex erfährt es, sobald es erreichbar ist.';
	@override String get plexRefused => 'Plex hat das nicht angenommen. Der Server ist vielleicht offline.';
	@override String get details => 'Details';
}

// Path: show
class _Translations$show$de extends Translations$show$en {
	_Translations$show$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get noEpisodes => 'Diese Serie hat keine Folgen auf dem Server.';
}

// Path: shell
class _Translations$shell$de extends Translations$shell$en {
	_Translations$shell$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get library => 'Mediathek';
	@override String get search => 'Suche';
	@override String get downloads => 'Downloads';
	@override String get settings => 'Einstellungen';
	@override String get exitTitle => 'Subnext Player beenden?';
	@override String get exit => 'Beenden';
	@override String get stay => 'Bleiben';
}

// Path: resume
class _Translations$resume$de extends Translations$resume$en {
	_Translations$resume$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get upNext => 'Als Nächstes';
	@override String get title => 'Weiterschauen';
	@override String get remove => 'Aus Weiterschauen entfernen';
}

// Path: library
class _Translations$library$de extends Translations$library$en {
	_Translations$library$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String sourceOn({required Object name}) => 'Auf ${name}';
	@override String alsoOn({required Object name}) => 'Auch auf ${name}';
	@override late final _Translations$library$placement$de placement = _Translations$library$placement$de._(_root);
	@override late final _Translations$library$tab$de tab = _Translations$library$tab$de._(_root);
	@override String serverTimeout({required Object server, required Object seconds}) => '${server} hat nicht innerhalb von ${seconds} Sekunden geantwortet. Er ist vielleicht im Ruhezustand oder nicht im Netzwerk.';
	@override String get allWatched => 'In Filme ist alles gesehen.';
	@override String get showAll => 'Alle anzeigen';
	@override String get noSources => 'Noch keine Quellen verbunden.';
	@override String nothingIn({required Object tab}) => 'Noch nichts in ${tab}.';
	@override String get addSource => 'Quelle hinzufügen';
	@override String sortFiltered({required Object sort}) => '${sort} · Ungesehen';
	@override String get sortBy => 'Sortieren nach';
	@override String get unwatchedOnly => 'Nur ungesehene';
	@override late final _Translations$library$shelf$de shelf = _Translations$library$shelf$de._(_root);
	@override late final _Translations$library$sort$de sort = _Translations$library$sort$de._(_root);
	@override late final _Translations$library$tile$de tile = _Translations$library$tile$de._(_root);
}

// Path: liveTv
class _Translations$liveTv$de extends Translations$liveTv$en {
	_Translations$liveTv$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override late final _Translations$liveTv$group$de group = _Translations$liveTv$group$de._(_root);
	@override String nowUntil({required Object title, required Object time}) => '${title} · bis ${time}';
	@override String get noPanel => 'Noch kein IPTV-Abo eingerichtet.';
	@override String get addOne => 'Hinzufügen';
	@override String get noCategories => 'Noch keine Sender ausgewählt.\nDein Anbieter hat Zehntausende, daher lädt Subnext Player nur die, die du auswählst.';
	@override String get chooseCategories => 'Kategorien auswählen';
	@override String get noChannels => 'Diese Kategorien haben keine Sender geliefert.';
	@override String get refresh => 'Senderliste aktualisieren';
	@override String get refreshFailed => 'Die Senderliste konnte nicht aktualisiert werden. Die bisherige wird angezeigt.';
	@override String noMatch({required Object query}) => 'Kein Sender passt zu „${query}“.';
	@override String searchHint({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Sender durchsuchen',
		other: '${n} Sender durchsuchen',
	);
	@override String get all => 'Alle';
	@override String get regionOther => 'Andere';
	@override late final _Translations$liveTv$guide$de guide = _Translations$liveTv$guide$de._(_root);
}

// Path: ai
class _Translations$ai$de extends Translations$ai$en {
	_Translations$ai$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override late final _Translations$ai$picks$de picks = _Translations$ai$picks$de._(_root);
	@override late final _Translations$ai$search$de search = _Translations$ai$search$de._(_root);
	@override String get presetOther => 'Andere';
	@override String get hintOpenRouter => 'Standard ist der kostenlose Router von OpenRouter, der pro Anfrage ein kostenloses Modell wählt. „Modelle laden“ listet den Rest, kostenlose zuerst.';
	@override String get hintGemini => 'Hol dir einen Schlüssel in Google AI Studio und wähle dann mit „Modelle laden“ eines aus. Mit Gemini kann Was läuft selbst bei Google suchen, wenn kein TV-Guide hinzugefügt ist.';
	@override String get hintNvidia => 'Hol dir einen Schlüssel auf build.nvidia.com. Standard ist ein kostenloses Nemotron-Modell; „Modelle laden“ listet den Rest. Kostenlose gehostete Modelle haben Nutzungsgrenzen und antworten manchmal langsam.';
	@override String get hintOllama => 'Verwende die Adresse deines Computers in diesem Netzwerk, zum Beispiel http://192.168.1.20:11434/v1. Nichts verlässt dein Netzwerk.';
	@override String get hintCustom => 'Jeder Dienst, der das Chat-Format von OpenAI spricht.';
	@override late final _Translations$ai$feature$de feature = _Translations$ai$feature$de._(_root);
	@override late final _Translations$ai$errors$de errors = _Translations$ai$errors$de._(_root);
	@override String consentTitle({required Object provider}) => 'Daten an ${provider} senden?';
	@override String consentBody({required Object feature, required Object provider, required Object sends}) => '${feature} sendet Folgendes an ${provider}: ${sends}';
	@override String get consentTail => 'Es geht direkt von diesem Gerät dorthin, nie über uns. Du kannst das in Einstellungen, KI-Funktionen wieder ausschalten.';
	@override String get notNow => 'Nicht jetzt';
	@override String get allow => 'Erlauben';
}

// Path: search
class _Translations$search$de extends Translations$search$en {
	_Translations$search$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override late final _Translations$search$filters$de filters = _Translations$search$filters$de._(_root);
	@override String get hint => 'Deine Quellen durchsuchen';
	@override String get prompt => 'Durchsuche Filme und Serien auf deinem Server.';
	@override String get keepTyping => 'Weiter tippen…';
	@override String noMatch({required Object query}) => 'Nichts passt zu „${query}“.';
	@override String get backToResults => 'Zurück zu den Ergebnissen';
	@override String get askAi => 'KI fragen';
	@override String get becauseYouWatched => 'Weil du gesehen hast: ';
}

// Path: whatsOn
class _Translations$whatsOn$de extends Translations$whatsOn$en {
	_Translations$whatsOn$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get chip => 'Was läuft';
	@override String get searching => 'Wird gesucht…';
	@override String nothingFound({required Object query}) => 'Zu "${query}" wurde nichts gefunden.';
	@override String noTimes({required Object query}) => 'Zu „${query}“ gab es Seiten, aber keine nannte Zeit und Sender für eine kommende Ausstrahlung.';
	@override late final _Translations$whatsOn$why$de why = _Translations$whatsOn$why$de._(_root);
	@override String lookedUp({required Object time}) => 'Online gefunden um ${time}. Die Zeiten stammen von den verlinkten Seiten; prüfe sie, bevor du dich darauf verlässt.';
	@override String get checkLocal => 'Das ist die landesweite Zeit. Dein lokaler Sender zeigt es vielleicht zu einer anderen Zeit, schau ins lokale Programm.';
	@override String foundOn({required Object site}) => 'Gefunden auf ${site}';
	@override String get onYourChannels => 'AUF DEINEN SENDERN';
	@override String get noBrowser => 'Für diese Seite konnte kein Browser geöffnet werden.';
	@override String get groundedBy => 'Mit Google gesucht';
	@override String startedAgo({required Object n}) => 'hat vor ${n} Min. begonnen';
	@override String mayBeOver({required Object n}) => 'hat vor ${n} Min. begonnen, vielleicht vorbei';
	@override String inMinutes({required Object n}) => 'in ${n} Min.';
	@override String inHours({required Object n}) => 'in ${n} Std.';
	@override String inDays({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: 'in ${n} Tag',
		other: 'in ${n} Tagen',
	);
	@override late final _Translations$whatsOn$errors$de errors = _Translations$whatsOn$errors$de._(_root);
	@override late final _Translations$whatsOn$guide$de guide = _Translations$whatsOn$guide$de._(_root);
	@override String get chooseChannel => 'Auf welchem Sender öffnen?';
	@override String get noChannelOfYours => 'Keiner deiner Sender zeigt das. Prüfe, ob die Kategorie dieses Senders in Live-TV ausgewählt ist.';
	@override String get stillMatching => 'Wird noch mit deinen Sendern abgeglichen…';
}

// Path: settings
class _Translations$settings$de extends Translations$settings$en {
	_Translations$settings$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override late final _Translations$settings$about$de about = _Translations$settings$about$de._(_root);
	@override late final _Translations$settings$privacy$de privacy = _Translations$settings$privacy$de._(_root);
	@override late final _Translations$settings$playback$de playback = _Translations$settings$playback$de._(_root);
	@override late final _Translations$settings$metadata$de metadata = _Translations$settings$metadata$de._(_root);
	@override late final _Translations$settings$ai$de ai = _Translations$settings$ai$de._(_root);
	@override late final _Translations$settings$appearance$de appearance = _Translations$settings$appearance$de._(_root);
	@override late final _Translations$settings$section$de section = _Translations$settings$section$de._(_root);
	@override late final _Translations$settings$advanced$de advanced = _Translations$settings$advanced$de._(_root);
	@override late final _Translations$settings$sources$de sources = _Translations$settings$sources$de._(_root);
}

// Path: onboarding
class _Translations$onboarding$de extends Translations$onboarding$en {
	_Translations$onboarding$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get tagline => 'Spiel ab, was deine verbundenen Quellen bieten.';
	@override String get blurb => 'Subnext Player spielt aus Quellen ab, die du selbst verbindest: einem Plex-Server, einem NAS zu Hause oder lokalen Dateien, oder optional einem IPTV-Anbieter oder einer Playlist. Wir hosten keine Inhalte.';
	@override String get localDesktop => 'Dateien auf diesem PC oder ein Ordner auf einem NAS zu Hause oder einer SMB-Freigabe.';
	@override String get localTv => 'Ein Ordner auf einem NAS zu Hause oder einer SMB-Freigabe.';
	@override String get local => 'Videos auf diesem Gerät oder ein Ordner auf einem NAS zu Hause oder einer SMB-Freigabe.';
	@override String get plexTv => 'Melde dich auf diesem Fernseher mit deinem eigenen Konto an.';
	@override String get plex => 'Deine persönliche Mediathek, mit deinem eigenen Konto.';
	@override String get advancedTv => 'Standardmäßig aus. In den Einstellungen einschalten.';
	@override String get advanced => 'Standardmäßig aus. Unter Quelle hinzufügen oder in den Einstellungen einschalten, um ein IPTV-Abo zu nutzen.';
	@override String get localTitle => 'Lokal & Netzwerk';
	@override String get advancedTitle => 'Erweiterte Quellen';
	@override String get addFirst => 'Erste Quelle hinzufügen';
	@override String get notNow => 'Nicht jetzt';
	@override String get connect => 'Quelle verbinden';
	@override String get addSource => 'Quelle hinzufügen';
	@override String get okKey => 'OK';
	@override String get toSelect => 'zum Auswählen';
}

// Path: addSource
class _Translations$addSource$de extends Translations$addSource$en {
	_Translations$addSource$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get privacy => 'Zugangsdaten bleiben auf diesem Gerät. Nichts wird an uns gesendet: Es gibt kein Konto und keinen Server dazwischen.';
	@override late final _Translations$addSource$kind$de kind = _Translations$addSource$kind$de._(_root);
	@override String get copyFromDevice => 'Von einem anderen Gerät kopieren';
	@override String get copyFromDeviceSub => 'Schon auf deinem Handy eingerichtet? Schick es hierher, statt alles neu einzutippen.';
	@override String get title => 'Quelle hinzufügen';
	@override String get advanced => 'Erweiterte Quellen';
	@override String get or => 'Oder';
	@override String get advancedHint => 'Hast du ein IPTV-Abo?';
	@override String get advancedSetUp => 'Live-TV einrichten';
	@override String get sourceType => 'Art der Quelle';
	@override String get plexRail => 'Mit einem Code verknüpfen';
	@override String get pcFiles => 'Dateien auf diesem PC';
	@override String get pcFilesSub => 'Ordner auswählen';
	@override String get smbRail => 'NAS oder Windows-Freigabe';
	@override String get copyRail => 'Vom Handy aus senden';
	@override String get keystore => 'Zugangsdaten werden im Schlüsselspeicher des Geräts abgelegt, nie in der Datenbank der App.';
	@override String get pick => 'Wähle zum Start eine Art von Quelle.';
}

// Path: plex
class _Translations$plex$de extends Translations$plex$en {
	_Translations$plex$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get connected => 'Plex verbunden.';
	@override String connectedTo({required Object name}) => 'Mit ${name} verbunden.';
	@override String get opening => 'Verbunden. Deine Mediathek wird geöffnet…';
	@override String get connect => 'Mit Plex verbinden';
	@override String get explain => 'Subnext Player spielt ab, was dein eigener Plex-Server bereits hat. Es wird nichts hochgeladen, und deine Kontodaten erreichen niemanden außer Plex.';
	@override String get contacting => 'Plex wird kontaktiert…';
	@override String enterCode({required Object link}) => 'Öffne auf einem beliebigen Gerät ${link} und gib ein:';
	@override String linkNoBrowser({required Object link}) => 'Auf diesem Gerät lässt sich ${link} nicht öffnen. Öffne es auf einem anderen Gerät.';
	@override String get signInBrowser => 'Mit Plex anmelden';
	@override String get useCode => 'Stattdessen einen Code verwenden';
	@override String get finishInBrowser => 'Erlaube Subnext Player auf der geöffneten Plex-Seite und kehre dann zu dieser App zurück.';
	@override String get openAgain => 'Plex erneut öffnen';
	@override String get browserFailed => 'Auf diesem Gerät lässt sich die Plex-Anmeldeseite nicht öffnen, daher hier stattdessen ein Code.';
	@override String get waiting => 'Warte auf Freigabe…';
	@override String get copyCode => 'Code kopieren';
	@override String get chooseServer => 'Server auswählen';
	@override String get allConnected => 'Alle Server dieses Kontos sind bereits verbunden.';
	@override String get yourServers => 'Deine Server';
	@override String get sharedWithYou => 'Mit dir geteilt';
	@override String get connecting => 'Wird verbunden… das kann ein paar Sekunden dauern';
	@override String get offline => 'Offline';
	@override String get relayOnly => 'Nur über Plex Relay, die Wiedergabe kann eingeschränkt sein';
	@override String get codeExpired => 'Dieser Code ist abgelaufen. Versuch es erneut.';
	@override String get noServers => 'Dieses Konto hat keine Plex-Server.';
	@override late final _Translations$plex$errors$de errors = _Translations$plex$errors$de._(_root);
}

// Path: local
class _Translations$local$de extends Translations$local$en {
	_Translations$local$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String noAccess({required Object where}) => 'Subnext Player kann deine Videos ohne Medienzugriff nicht sehen. Du kannst ihn in ${where} erteilen.';
	@override String get settingsIos => 'der App Einstellungen';
	@override String get settingsAndroid => 'den Android-Einstellungen';
	@override String get intro => 'Spiel Videos ab, die auf diesem Gerät gespeichert sind.\nSubnext Player fragt nur nach Zugriff auf Videos, nie auf alle Dateien.';
	@override String get allowAccess => 'Zugriff auf Videos erlauben';
	@override String get pickFolderInstead => 'Oder stattdessen einen Ordner wählen';
	@override String get addShare => 'Netzwerkfreigabe hinzufügen';
	@override String get shares => 'Netzwerkfreigaben';
	@override String get pickedFolders => 'Ausgewählte Ordner';
	@override String get onDevice => 'Auf diesem Gerät';
	@override String get noVideos => 'Keine Videos auf diesem Gerät gefunden.';
	@override String get addFolderShort => 'Ordner hinzufügen';
	@override String get addShareShort => 'Freigabe hinzufügen';
	@override String get scanDevice => 'Dieses Gerät durchsuchen';
	@override String get forgetFolder => 'Diesen Ordner vergessen';
	@override String get folder => 'Ordner';
	@override String safUnreadable({required Object error}) => 'Dieser Ordner ist nicht mehr lesbar. Vielleicht hat Android die Berechtigung entzogen, also entferne ihn und wähle ihn erneut.\n\n${error}';
	@override String get safEmpty => 'Hier sind keine Videos oder Unterordner.';
}

// Path: smb
class _Translations$smb$de extends Translations$smb$en {
	_Translations$smb$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String connectFailed({required Object error}) => 'Verbindung fehlgeschlagen: ${error}';
	@override String get title => 'Netzwerkfreigabe hinzufügen';
	@override String get explain => 'Ein NAS oder ein freigegebener Ordner auf einem anderen Computer in deinem Netzwerk.';
	@override String get host => 'Serveradresse';
	@override String get hostHint => 'z. B. nas';
	@override String get username => 'Benutzername';
	@override String get password => 'Passwort';
	@override String get domain => 'Domäne (optional)';
	@override String get name => 'Name (optional)';
	@override String get connectAndAdd => 'Verbinden und hinzufügen';
	@override String get gone => 'Diese Freigabe ist nicht mehr eingerichtet.';
	@override String unreachable({required Object error}) => 'Diese Freigabe war nicht erreichbar. Der Server ist vielleicht im Ruhezustand oder nicht im Netzwerk.\n\n${error}';
	@override String get empty => 'Hier sind keine Videos oder Ordner.';
}

// Path: xtream
class _Translations$xtream$de extends Translations$xtream$en {
	_Translations$xtream$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get lineGone => 'Dieses Abo ist nicht mehr eingerichtet.';
	@override late final _Translations$xtream$catalogue$de catalogue = _Translations$xtream$catalogue$de._(_root);
	@override late final _Translations$xtream$errors$de errors = _Translations$xtream$errors$de._(_root);
	@override String get everythingElse => 'Alles andere';
	@override late final _Translations$xtream$series$de series = _Translations$xtream$series$de._(_root);
	@override String get remove => 'Entfernen';
	@override String get add => 'IPTV-Abo hinzufügen';
	@override late final _Translations$xtream$addLine$de addLine = _Translations$xtream$addLine$de._(_root);
	@override late final _Translations$xtream$picker$de picker = _Translations$xtream$picker$de._(_root);
	@override late final _Translations$xtream$channels$de channels = _Translations$xtream$channels$de._(_root);
	@override late final _Translations$xtream$groupCheck$de groupCheck = _Translations$xtream$groupCheck$de._(_root);
	@override late final _Translations$xtream$check$de check = _Translations$xtream$check$de._(_root);
	@override late final _Translations$xtream$hidden$de hidden = _Translations$xtream$hidden$de._(_root);
	@override late final _Translations$xtream$setup$de setup = _Translations$xtream$setup$de._(_root);
	@override late final _Translations$xtream$connected$de connected = _Translations$xtream$connected$de._(_root);
	@override Map<String, String> get regions => {
		'uk': 'Vereinigtes Königreich',
		'us': 'USA',
		'ca': 'Kanada',
		'au': 'Australien',
		'en': 'Englisch',
		'de': 'Deutschland',
		'at': 'Österreich',
		'ch': 'Schweiz',
		'fr': 'Frankreich',
		'be': 'Belgien',
		'nl': 'Niederlande',
		'es': 'Spanien',
		'latam': 'Lateinamerika',
		'pt': 'Portugal',
		'br': 'Brasilien',
		'it': 'Italien',
		'pl': 'Polen',
		'tr': 'Türkei',
		'gr': 'Griechenland',
		'ro': 'Rumänien',
		'ru': 'Russland',
		'ar': 'Arabisch',
		'in': 'Indien',
		'pk': 'Pakistan',
		'af': 'Afrika',
		'jp': 'Japan',
		'kr': 'Korea',
		'cn': 'China',
	};
	@override Map<String, String> get kinds => {
		'news': 'Nachrichten',
		'sport': 'Sport',
		'kids': 'Kinder',
		'films': 'Filme',
		'docs': 'Dokumentation',
		'music': 'Musik',
		'entertainment': 'Unterhaltung',
	};
	@override late final _Translations$xtream$watch$de watch = _Translations$xtream$watch$de._(_root);
	@override late final _Translations$xtream$review$de review = _Translations$xtream$review$de._(_root);
}

// Path: transfer
class _Translations$transfer$de extends Translations$transfer$en {
	_Translations$transfer$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get noNetwork => 'Dieses Gerät ist in keinem WLAN- oder Ethernet-Netzwerk. Verbinde es mit demselben Netzwerk wie das andere Gerät und versuch es erneut.';
	@override String cannotListen({required Object error}) => 'Empfang konnte nicht gestartet werden: ${error}';
	@override String get expired => 'Dieser Code ist abgelaufen. Starte neu, um einen neuen zu bekommen.';
	@override String wentWrong({required Object error}) => 'Etwas ist schiefgelaufen: ${error}';
	@override String get wentWrongPlain => 'Etwas ist schiefgelaufen.';
	@override String get gettingReady => 'Wird vorbereitet…';
	@override String get waitingOther => 'Warte auf das andere Gerät…';
	@override String get copyCode => 'Code kopieren';
	@override String get scanInstead => 'Stattdessen seinen Code scannen';
	@override String get typeInstead => 'Stattdessen seinen Code eingeben';
	@override String get done => 'Fertig';
	@override String get close => 'Schließen';
	@override late final _Translations$transfer$receive$de receive = _Translations$transfer$receive$de._(_root);
	@override late final _Translations$transfer$pairing$de pairing = _Translations$transfer$pairing$de._(_root);
	@override late final _Translations$transfer$pane$de pane = _Translations$transfer$pane$de._(_root);
	@override late final _Translations$transfer$notes$de notes = _Translations$transfer$notes$de._(_root);
	@override late final _Translations$transfer$send$de send = _Translations$transfer$send$de._(_root);
	@override late final _Translations$transfer$item$de item = _Translations$transfer$item$de._(_root);
	@override late final _Translations$transfer$client$de client = _Translations$transfer$client$de._(_root);
}

// Path: mediaBrowser
class _Translations$mediaBrowser$de extends Translations$mediaBrowser$en {
	_Translations$mediaBrowser$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override late final _Translations$mediaBrowser$errors$de errors = _Translations$mediaBrowser$errors$de._(_root);
	@override String get title => 'Mit Jellyfin oder Emby verbinden';
	@override String get explain => 'Subnext Player spielt ab, was dein eigener Server bereits hat. Deine Anmeldung bleibt auf diesem Gerät und erreicht niemanden außer deinem Server.';
	@override String get address => 'Serveradresse';
	@override String get addressHint => 'z. B. 192.168.1.20:8096';
	@override String get find => 'Server suchen';
	@override String get finding => 'Server wird gesucht…';
	@override String found({required Object name, required Object kind, required Object version}) => '${name} · ${kind} ${version}';
	@override String get username => 'Benutzername';
	@override String get password => 'Passwort';
	@override String get signIn => 'Anmelden';
	@override String get signingIn => 'Wird angemeldet…';
	@override String get useQuickConnect => 'Stattdessen Quick Connect verwenden';
	@override String get usePassword => 'Stattdessen Benutzername und Passwort verwenden';
	@override String get quickConnectExplain => 'Öffne auf einem Handy oder Computer, der schon bei Jellyfin angemeldet ist, dein Profil, Quick Connect, und gib ein:';
	@override String get waiting => 'Warte auf Freigabe…';
	@override String get otherAddress => 'Andere Adresse verwenden';
	@override String connected({required Object name}) => 'Mit ${name} verbunden.';
}

// Path: trackers
class _Translations$trackers$de extends Translations$trackers$en {
	_Translations$trackers$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override late final _Translations$trackers$errors$de errors = _Translations$trackers$errors$de._(_root);
	@override String get malCaught => 'Angemeldet. Du kannst dieses Fenster schließen und zu Subnext Player zurückkehren.';
	@override String get intro => 'Sende, was du auf deinen eigenen Servern zu Ende schaust, an einen Verlaufsdienst. Nichts aus IPTV wird gesendet, und nichts geht an uns.';
	@override String get animeNote => 'AniList und MyAnimeList bekommen nur Titel, die dein Server als Anime kennzeichnet, gesucht nach Namen.';
	@override String signedInAs({required Object name}) => 'Angemeldet als ${name}';
	@override String get signedIn => 'Angemeldet';
	@override String get notConnected => 'Nicht verbunden';
	@override String get signIn => 'Anmelden';
	@override String get signOut => 'Abmelden';
	@override String pending({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '1 Wiedergabe wartet darauf, gesendet zu werden.',
		other: '${n} Wiedergaben warten darauf, gesendet zu werden.',
	);
	@override String consentTitle({required Object service}) => 'Deine Wiedergaben an ${service} senden?';
	@override String consentBody({required Object service}) => 'Wenn du einen Film oder eine Folge von deinem eigenen Plex-, Jellyfin- oder Emby-Server zu Ende schaust, sendet Subnext Player an ${service} den Titel, das Jahr, die IMDb-, TMDB- oder TVDB-ID und wann du es gesehen hast. Es geht direkt von diesem Gerät an ${service}, nie über uns. Nichts aus IPTV wird gesendet. Du kannst dich jederzeit unter Einstellungen, Wiedergabe-Tracking abmelden.';
	@override String consentAnime({required Object service}) => 'An ${service} gehen nur Titel, die dein Server als Anime kennzeichnet, und sie werden über eine Suche nach ihrem Namen bei ${service} gefunden.';
	@override String get agree => 'Weiter';
	@override String get notNow => 'Nicht jetzt';
	@override String signInTitle({required Object service}) => 'Bei ${service} anmelden';
	@override String deviceCodeExplain({required Object url}) => 'Öffne auf einem beliebigen Gerät ${url} und gib ein:';
	@override String get waiting => 'Warte auf Freigabe…';
	@override String browserExplain({required Object service}) => 'Öffne diese Adresse in einem Browser, melde dich bei ${service} an und erlaube Subnext Player. Füge dann unten ein, was ${service} dir gibt.';
	@override String get anilistPaste => 'AniList zeigt nach der Freigabe ein langes Token an. Kopiere es vollständig.';
	@override String get malPaste => 'Auf diesem Gerät schließt die App die Anmeldung selbst ab. War der Browser woanders, endet er auf einer Seite, die nicht lädt: Kopiere deren vollständige Adresse.';
	@override String get tvHint => 'Auf einem Fernseher melde dich auf dem Handy an und übertrage es mit Auf ein anderes Gerät übertragen hierher.';
	@override String get pasteLabel => 'Hier einfügen';
	@override String get finish => 'Anmeldung abschließen';
	@override String get copyAddress => 'Adresse kopieren';
	@override String connected({required Object service}) => 'Mit ${service} verbunden.';
}

// Path: seerr
class _Translations$seerr$de extends Translations$seerr$en {
	_Translations$seerr$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override late final _Translations$seerr$errors$de errors = _Translations$seerr$errors$de._(_root);
	@override String get intro => 'Verbinde deinen eigenen Overseerr-, Jellyseerr- oder Seerr-Server, um Filme und Serien anzufragen, die deine Mediathek noch nicht hat. Anfragen gehen an deinen Server und nirgendwo sonst; wer ihn betreibt, entscheidet über den Rest.';
	@override String get address => 'Serveradresse';
	@override String get addressHint => 'z. B. 192.168.1.20:5055';
	@override String get find => 'Server suchen';
	@override String get withPlex => 'Mit meinem Plex-Konto anmelden';
	@override String get withPassword => 'Mit Benutzername und Passwort anmelden';
	@override String get withKey => 'API-Schlüssel verwenden';
	@override String get username => 'Benutzername oder E-Mail';
	@override String get password => 'Passwort';
	@override String get apiKey => 'API-Schlüssel';
	@override String get keyNote => 'Ein API-Schlüssel handelt als Administrator des Servers, Anfragen damit laufen also nicht unter deinem Namen. Melde dich lieber an.';
	@override String get connect => 'Verbinden';
	@override String get connecting => 'Wird verbunden…';
	@override String connected({required Object title, required Object name}) => 'Mit ${title} verbunden als ${name}';
	@override String get disconnect => 'Trennen';
	@override String get myRequests => 'Deine letzten Anfragen';
	@override String get none => 'Noch keine Anfragen.';
	@override String get statusPending => 'Wartet auf Freigabe';
	@override String get statusApproved => 'Freigegeben';
	@override String get statusDeclined => 'Abgelehnt';
	@override String get statusAvailable => 'Verfügbar';
	@override String rowTitle({required Object title}) => 'Bei ${title} anfragen';
	@override String get requested => 'Angefragt';
	@override String get partial => 'Teilweise verfügbar';
	@override String askTitle({required Object title}) => '${title} anfragen?';
	@override String askMovie({required Object server}) => 'Damit bittest du ${server}, den Film hinzuzufügen. Wer ihn betreibt, entscheidet darüber.';
	@override String askShow({required Object server}) => 'Damit bittest du ${server}, alle Staffeln hinzuzufügen. Wer ihn betreibt, entscheidet darüber.';
	@override String get request => 'Anfragen';
	@override String sent({required Object title}) => '${title} angefragt.';
}

// Path: film
class _Translations$film$de extends Translations$film$en {
	_Translations$film$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get play => 'Abspielen';
	@override String resume({required Object time}) => 'Fortsetzen ab ${time}';
	@override String get fromStart => 'Von vorn abspielen';
	@override String get gone => 'Dieser Film ist nicht mehr auf dem Server, oder der Server ist nicht erreichbar.';
	@override String get trailer => 'Trailer';
	@override String get trailerNoApp => 'Auf diesem Gerät kann nichts den Trailer öffnen.';
	@override String rtAudience({required Object pct}) => 'RT Publikum ${pct}%';
}

// Path: errors
class _Translations$errors$de extends Translations$errors$en {
	_Translations$errors$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get addressHidden => '(Adresse verborgen)';
}

// Path: player.upNext
class _Translations$player$upNext$de extends Translations$player$upNext$en {
	_Translations$player$upNext$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get title => 'Als Nächstes';
	@override String playingIn({required Object seconds}) => 'Wiedergabe in ${seconds} s';
	@override String get playNow => 'Jetzt abspielen';
}

// Path: player.stats
class _Translations$player$stats$de extends Translations$player$stats$en {
	_Translations$player$stats$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get title => 'Wiedergabe-Infos';
	@override String get show => 'Wiedergabe-Infos zeigen';
	@override String get hide => 'Wiedergabe-Infos ausblenden';
	@override String get waiting => 'Warte auf den Player…';
	@override String get video => 'Video';
	@override String get audio => 'Audio';
	@override String get container => 'Container';
	@override String get decoder => 'Decoder';
	@override String get software => 'Software';
	@override String hardware({required Object name}) => '${name}, Hardware';
	@override String get output => 'Ausgabe';
	@override String get buffer => 'Puffer';
	@override String get network => 'Netzwerk';
	@override String get dropped => 'Verworfene Bilder';
	@override String droppedValue({required Object output, required Object decoder}) => '${output} bei der Ausgabe, ${decoder} beim Decodieren';
	@override String channels({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Kanal',
		other: '${n} Kanäle',
	);
}

// Path: downloads.errors
class _Translations$downloads$errors$de extends Translations$downloads$errors$en {
	_Translations$downloads$errors$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get serverNotConnected => 'Dieser Server ist nicht verbunden. Verbinde ihn in den Einstellungen neu und setze dann fort.';
	@override String get sizeMismatch => 'Die Datei hat nicht die Größe, die der Server gemeldet hat. Versuch es erneut.';
	@override String get cannotWrite => 'Die Datei konnte nicht geschrieben werden. Vielleicht ist der Speicher des Geräts voll.';
	@override String get changedOnServer => 'Die Datei hat sich auf dem Server geändert. Starte den Download neu.';
	@override String get refused => 'Der Server erlaubt diesem Gerät nicht, das herunterzuladen.';
	@override String status({required Object code}) => 'Der Server hat mit ${code} geantwortet.';
	@override String get dropped => 'Die Verbindung ist zwischendurch abgebrochen. Zum Weitermachen fortsetzen.';
	@override String get unreachable => 'Der Server war nicht erreichbar. Prüfe die Verbindung und setze fort.';
	@override String get timeout => 'Der Server hat zu lange nicht geantwortet.';
}

// Path: downloads.rule
class _Translations$downloads$rule$de extends Translations$downloads$rule$en {
	_Translations$downloads$rule$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get off => 'Folgen heruntergeladen halten';
	@override String keeping({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: 'Die nächste Folge bleibt heruntergeladen',
		other: 'Die nächsten ${n} Folgen bleiben heruntergeladen',
	);
	@override String get explain => 'Lädt die nächsten ungesehenen Folgen herunter und füllt sie beim Anschauen nach, solange die App geöffnet ist. Gesehene Folgen, die es heruntergeladen hat, werden entfernt.';
	@override String get choiceOff => 'Aus';
	@override String choice({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: 'Nächste Folge',
		other: 'Nächste ${n} Folgen',
	);
}

// Path: library.placement
class _Translations$library$placement$de extends Translations$library$placement$en {
	_Translations$library$placement$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get movies => 'Filme';
	@override String get series => 'Serien';
	@override String get hidden => 'Ausgeblendet';
}

// Path: library.tab
class _Translations$library$tab$de extends Translations$library$tab$en {
	_Translations$library$tab$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get movies => 'Filme';
	@override String get series => 'Serien';
	@override String get localNetwork => 'Lokal & Netzwerk';
	@override String get liveTv => 'Live-TV';
	@override String get emptyMovies => 'Keine Filme auf diesem Server.';
	@override String get emptySeries => 'Keine Serien auf diesem Server.';
	@override String get emptyLocalNetwork => 'Noch keine Ordner oder Netzwerkfreigaben.\nGerätespeicher und SMB-Freigaben lassen sich in dieser Version nicht verbinden.';
	@override String get emptyLiveTv => 'Noch kein IPTV-Abo eingerichtet.\nFüge eines unter Quelle hinzufügen hinzu.';
	@override String countMovies({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Film',
		other: '${n} Filme',
	);
	@override String countSeries({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Serie',
		other: '${n} Serien',
	);
	@override String countItems({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Eintrag',
		other: '${n} Einträge',
	);
	@override String countChannels({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Sender',
		other: '${n} Sender',
	);
}

// Path: library.shelf
class _Translations$library$shelf$de extends Translations$library$shelf$en {
	_Translations$library$shelf$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get seeAll => 'Alle ansehen';
	@override String titles({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Titel',
		other: '${n} Titel',
	);
	@override String get gone => 'Hier ist nichts mehr.';
}

// Path: library.sort
class _Translations$library$sort$de extends Translations$library$sort$en {
	_Translations$library$sort$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get title => 'Titel';
	@override String get recentlyAdded => 'Zuletzt hinzugefügt';
	@override String get year => 'Jahr';
	@override String get releaseDate => 'Erscheinungsdatum';
}

// Path: library.tile
class _Translations$library$tile$de extends Translations$library$tile$en {
	_Translations$library$tile$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get series => 'Serie';
	@override String get movie => 'Film';
	@override String get watched => 'Gesehen';
	@override String percentWatched({required Object percent}) => '${percent} % gesehen';
	@override String unwatchedEpisodes({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} ungesehene Folge',
		other: '${n} ungesehene Folgen',
	);
}

// Path: liveTv.group
class _Translations$liveTv$group$de extends Translations$liveTv$group$en {
	_Translations$liveTv$group$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get favourites => 'Favoriten';
	@override String numbered({required Object n}) => 'Kategorie ${n}';
	@override String get other => 'Sonstige';
}

// Path: liveTv.guide
class _Translations$liveTv$guide$de extends Translations$liveTv$guide$en {
	_Translations$liveTv$guide$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get open => 'TV-Programm';
	@override String get channel => 'Programm des Senders';
	@override String get failed => 'Das Programm dieses Senders konnte nicht geladen werden.';
	@override String get watchLive => 'Live ansehen';
	@override String catchUpDays({required Object n}) => 'Dein Anbieter speichert ${n} Tage dieses Senders: vergangene Sendungen mit Markierung lassen sich von Anfang an ansehen.';
	@override String get none => 'Dein Anbieter hat für diesen Sender kein Programm.';
	@override String get noneShort => 'Kein Programm';
	@override String get onNow => 'Läuft jetzt';
	@override String get watchFromStart => 'Von Anfang an';
	@override String get earlier => 'Früher';
	@override String get later => 'Später';
}

// Path: ai.picks
class _Translations$ai$picks$de extends Translations$ai$picks$en {
	_Translations$ai$picks$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get yourProvider => 'deinen Anbieter';
	@override String get ask => 'Was soll ich schauen?';
	@override String askExplain({required Object provider}) => 'Lass ${provider} aus deiner eigenen Mediathek auswählen.';
	@override String get pickedBy => 'Für dich ausgewählt von ';
	@override String get updating => 'Wird aktualisiert';
	@override String get again => 'Noch mal';
	@override String get preparing => 'Deine Vorschläge werden vorbereitet...';
}

// Path: ai.search
class _Translations$ai$search$de extends Translations$ai$search$en {
	_Translations$ai$search$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String asking({required Object provider}) => '${provider} wird gefragt...';
	@override String searching({required Object searched, required Object covered}) => 'Deine Mediathek wird durchsucht... ${searched} von ${covered} Titeln';
	@override String get emptyLibrary => 'In deiner Mediathek gibt es noch nichts zu durchsuchen.';
	@override String notFound({required Object total}) => 'Das Modell hat unter ${total} Titeln nichts Passendes gefunden. Beschreib es mal anders.';
	@override String notFoundFirst({required Object covered, required Object total}) => 'Das Modell hat unter den ersten ${covered} von ${total} Titeln nichts Passendes gefunden. Beschreib es mal anders.';
	@override String stillSearching({required Object searched, required Object covered}) => 'Suche läuft noch: ${searched} von ${covered} Titeln';
	@override String searchedFirst({required Object covered, required Object total}) => 'Die ersten ${covered} von ${total} Titeln wurden durchsucht';
	@override String pickedFor({required Object provider, required Object query}) => 'Von ${provider} ausgewählt für „${query}“';
	@override String get searchAgain => 'Erneut suchen';
	@override String partsFailed({required Object failed, required Object parts}) => '${failed} von ${parts} Teilen konnten nicht durchsucht werden, daher wurde ein Teil deiner Mediathek nicht angesehen. Der Anbieter begrenzt vielleicht die Anfragen';
}

// Path: ai.feature
class _Translations$ai$feature$de extends Translations$ai$feature$en {
	_Translations$ai$feature$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get naturalSearch => 'Suche in natürlicher Sprache';
	@override String get naturalSearchSends => 'Dein Suchtext sowie die Titel und Jahre in deiner Mediathek.';
	@override String get naturalSearchTiming => 'Eine große Mediathek wird in mehreren Anfragen mit je einigen hundert Titeln gesendet, eine Suche stellt also mehr als eine.';
	@override String get recommendations => 'Empfehlungen';
	@override String get recommendationsSends => 'Die Filme, die du zuletzt gesehen hast, sowie Titel und Jahre dessen, was du in deiner Mediathek noch nicht gesehen hast.';
	@override String get recommendationsTiming => 'Vorschläge werden kurz nach dem Öffnen der App im Hintergrund vorbereitet, aber nur, wenn sich geändert hat, was du gesehen hast, oder sie älter als einen Tag sind, also nicht bei jedem Start.';
	@override String get whatsOn => 'Was läuft';
	@override String get whatsOnSends => 'Die Namen der Sender in deinem TV-Guide und deiner eigenen Sender, die dazu passen könnten, damit gewählt werden kann, welche von deinen sie ausstrahlen. Mit Gemini und ohne Guide auch dein Suchtext, den Google durchsucht. Sonst nichts über deine Sender oder Quellen.';
}

// Path: ai.errors
class _Translations$ai$errors$de extends Translations$ai$errors$en {
	_Translations$ai$errors$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get ranOutThinking => 'Dem Modell ist beim Nachdenken der Platz für die Antwort ausgegangen, und es hat nie geantwortet. Ein Modell, das nicht erst „nachdenkt“, funktioniert besser.';
	@override String get empty => 'Das Modell hat eine leere Antwort geschickt.';
	@override String rejectedKey({required Object suffix}) => 'Der Anbieter hat diesen Schlüssel abgelehnt${suffix}.';
	@override String noCredit({required Object suffix}) => 'Der Anbieter meldet, dass dieses Konto kein Guthaben mehr hat${suffix}.';
	@override String unknownModel({required Object suffix}) => 'Der Anbieter kennt dieses Modell oder diese Adresse nicht${suffix}.';
	@override String rateLimited({required Object suffix}) => 'Der Anbieter drosselt diesen Schlüssel. Versuch es gleich noch einmal${suffix}.';
	@override String serverError({required Object status, required Object suffix}) => 'Beim Anbieter ist ein Problem aufgetreten (HTTP ${status})${suffix}.';
	@override String get timeout => 'Der Anbieter hat zu lange nicht geantwortet.';
	@override String get unreachable => 'Der Anbieter war nicht erreichbar. Prüfe die Adresse.';
	@override String failed({required Object suffix}) => 'Die Anfrage ist fehlgeschlagen${suffix}.';
	@override String failedStatus({required Object status, required Object suffix}) => 'Die Anfrage ist fehlgeschlagen (HTTP ${status})${suffix}.';
	@override String get fillIn => 'Gib die Adresse und das Modell an.';
	@override String get needsKey => 'Dieser Anbieter braucht einen API-Schlüssel.';
	@override String get notSetUp => 'Es ist kein KI-Anbieter eingerichtet.';
	@override String get searchOff => 'Die Suche in natürlicher Sprache ist für diesen Anbieter ausgeschaltet.';
	@override String get searchFailed => 'Die Suche ist fehlgeschlagen.';
	@override String get noSignal => 'Schau zuerst einen Film, damit es etwas gibt, worauf Vorschläge aufbauen können.';
	@override String get noPicks => 'Das Modell hat diesmal nichts ausgewählt.';
	@override String get alreadyAdded => 'Dieser Anbieter mit diesem Modell ist schon eingerichtet.';
}

// Path: search.filters
class _Translations$search$filters$de extends Translations$search$filters$en {
	_Translations$search$filters$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String decadeOldest({required Object decade}) => '${decade}er und früher';
	@override String decade({required Object decade}) => '${decade}er';
	@override String get type => 'Art';
	@override String get movies => 'Filme';
	@override String get series => 'Serien';
	@override String get source => 'Quelle';
	@override String get unknownSource => 'Unbekannte Quelle';
	@override String get year => 'Jahr';
	@override String get language => 'Sprache';
	@override String get languageNote => 'Aus IPTV-Kategorienamen erraten. Plex-Titel haben hier keine Sprache.';
	@override String get genre => 'Genre';
	@override String get rating => 'Bewertung';
	@override String get ratingNote => 'TMDB-Nutzerbewertung von 10. Titel ohne TMDB-Bewertung werden ausgelassen.';
	@override String get originalLanguage => 'Originalsprache';
	@override String get originalLanguageNote => 'Die Sprache, in der der Titel gedreht wurde, laut TMDB. Eine synchronisierte Fassung behält hier ihre Originalsprache.';
	@override String get clear => 'Zurücksetzen';
	@override String get noMatches => 'Nichts passt zu diesen Filtern.';
	@override String get clearAll => 'Filter zurücksetzen';
	@override String chip({required Object label, required Object value}) => '${label}: ${value}';
	@override String get any => 'Beliebig';
}

// Path: whatsOn.why
class _Translations$whatsOn$why$de extends Translations$whatsOn$why$en {
	_Translations$whatsOn$why$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get unreadable => 'Die Antwort der KI war nicht lesbar.';
	@override String get noneListed => 'Die KI fand auf diesen Seiten keine kommende Ausstrahlung mit Zeit und Sender.';
	@override String dropped({required Object n, required Object reasons}) => 'Die KI nannte ${n}, und die Prüfungen ließen sie weg: ${reasons}.';
	@override String missing({required Object n}) => '${n} ohne Sender';
	@override String noZone({required Object n}) => '${n} ohne Zeitzone';
	@override String badTime({required Object n}) => '${n} mit unmöglicher Zeit';
	@override String noSource({required Object n}) => '${n} nicht von einer gefundenen Seite';
	@override String over({required Object n}) => '${n} schon vorbei oder lange begonnen';
	@override String tooFar({required Object n}) => '${n} mehr als einen Monat entfernt';
}

// Path: whatsOn.errors
class _Translations$whatsOn$errors$de extends Translations$whatsOn$errors$en {
	_Translations$whatsOn$errors$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get notSetUp => 'Was läuft braucht eine TV-Guide-Adresse oder Google Gemini als KI-Anbieter unter Einstellungen, KI-Funktionen.';
	@override String get notAllowed => 'Was läuft ist unter Einstellungen, KI-Funktionen ausgeschaltet.';
}

// Path: whatsOn.guide
class _Translations$whatsOn$guide$de extends Translations$whatsOn$guide$en {
	_Translations$whatsOn$guide$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get title => 'TV-Guide für Was läuft';
	@override String get intro => 'Was läuft liest kommende Sendungen aus einem XMLTV-Guide, den du hinzufügst (eine .xml- oder .xml.gz-Adresse). Die App liefert keinen mit. Die Zeiten stammen aus dem Guide, die Suche läuft auf diesem Gerät.';
	@override String get addressLabel => 'Guide-Adresse';
	@override String get size => 'Ein landesweiter Guide kann zig Megabyte groß sein. Er wird hier geladen und alle paar Stunden aktualisiert, also nutze WLAN.';
	@override String get add => 'Prüfen und hinzufügen';
	@override String get checking => 'Wird geprüft…';
	@override String get remove => 'Entfernen';
	@override String get credit => 'Aus deinem TV-Guide';
	@override String get fromYourGuide => 'Aus deinem TV-Guide';
	@override String lookedUp({required Object time}) => 'Um ${time} aus deinem TV-Guide gelesen. Guides ändern sich; prüfe eine Zeit, bevor du dich darauf verlässt.';
	@override String get onYourChannelsAi => 'AUF DEINEN SENDERN (VON KI GEWÄHLT)';
	@override late final _Translations$whatsOn$guide$errors$de errors = _Translations$whatsOn$guide$errors$de._(_root);
	@override String fromAccount({required Object name}) => '${name} hat ein eigenes TV-Programm';
	@override String get fromAccountNote => 'Es kann groß sein: bei einem Anbieter über 250 MB, geladen bei der ersten Suche in Was läuft und auf diesem Gerät gespeichert. Am besten im WLAN hinzufügen.';
	@override String get useAccount => 'Dieses Programm verwenden';
}

// Path: settings.about
class _Translations$settings$about$de extends Translations$settings$about$en {
	_Translations$settings$about$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get versionLoading => 'Version …';
	@override String version({required Object version, required Object build}) => 'Version ${version} (${build})';
	@override String get privacyPolicy => 'Datenschutzerklärung';
	@override String get privacySummary => 'Kein Konto, kein eigener Server und keine Analyse. Die vollständige Erklärung steht unter:';
	@override String get licences => 'Open-Source-Lizenzen';
}

// Path: settings.privacy
class _Translations$settings$privacy$de extends Translations$settings$privacy$en {
	_Translations$settings$privacy$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get summary => 'Subnext Player hat keinen eigenen Server und keine Analyse. Was es speichert, bleibt auf diesem Gerät, und Daten gehen nur an die Quellen, an TMDB und an den KI-Anbieter, die du selbst verbindest.';
	@override String get cachedData => 'Zwischengespeicherte Daten';
	@override String get cachedExplain => 'Deine Mediathekslisten, TMDB-Abfragen und KI-Vorschläge werden gespeichert, damit die App schnell öffnet. Alte Einträge löschen sich selbst, nach 30 Tagen bei einer Mediathek und nach 90 bei einer Abfrage, und die Daten einer Quelle verschwinden, wenn du sie entfernst. Jetzt zu leeren lässt deine Quellen, Schlüssel, Einstellungen und deinen Verlauf unberührt, und alles wird bei Bedarf neu geladen.';
	@override String get clearing => 'Wird geleert...';
	@override String get clear => 'Zwischenspeicher leeren';
	@override String get cleared => 'Geleert. Deine Mediathek wird neu geladen.';
}

// Path: settings.playback
class _Translations$settings$playback$de extends Translations$settings$playback$en {
	_Translations$settings$playback$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get skip => 'Zurück- und vorspringen';
	@override String get skipExplain => 'Die Sprungtasten, die Vor- und Rückspultasten einer Fernbedienung und der erste Schritt beim Bewegen auf der Zeitleiste.';
	@override String get audioLanguage => 'Bevorzugte Audiosprache';
	@override String get audioLanguageExplain => 'Wird verwendet, wenn eine Datei mehr als eine Audiospur hat. Sonst läuft die Standardspur der Datei.';
	@override String get fileDefault => 'Standard der Datei';
	@override String get showSubtitles => 'Untertitel anzeigen';
	@override String get showSubtitlesExplain => 'Einschalten, wenn eine Datei welche hat. Im Player kannst du jederzeit wechseln.';
	@override String get subtitleLanguage => 'Bevorzugte Untertitelsprache';
	@override String get subtitleLanguageExplain => 'Hat eine Datei keine Untertitel in dieser Sprache, werden keine angezeigt.';
	@override String get any => 'Beliebig';
	@override String get size => 'Größe';
	@override String get sizeExplain => 'Für Textuntertitel wie SRT und ASS.';
}

// Path: settings.metadata
class _Translations$settings$metadata$de extends Translations$settings$metadata$en {
	_Translations$settings$metadata$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get consent => 'Dabei wird bei TMDB das Erscheinungsdatum jedes Films und jeder Serie in deiner Mediathek abgefragt, im Hintergrund und immer nur ein paar auf einmal. Dazu wird von jedem der Titel (und das Jahr, falls vorhanden) von diesem Gerät an TMDB gesendet, und an niemanden sonst, nicht nur die, nach denen du suchst. Außerdem werden Genre und Bewertung für die Filter ergänzt. Die Ergebnisse bleiben 90 Tage auf diesem Gerät, und bereits abgefragte Titel werden nicht noch einmal abgefragt.\n\nDu kannst das jederzeit ausschalten. Wenn du deinen TMDB-Schlüssel entfernst, wird es ebenfalls ausgeschaltet.';
	@override String get consentTitle => 'Titel deiner Mediathek an TMDB senden?';
	@override String get notNow => 'Nicht jetzt';
	@override String get lookThemUp => 'Abfragen';
	@override String get waiting => 'Warte, bis deine Mediathek geladen ist.';
	@override String get stopped => 'Pausiert: TMDB antwortet nicht mehr. Es geht beim nächsten Öffnen der App weiter, und was gefunden wurde, bleibt erhalten.';
	@override String running({required Object settled, required Object total}) => '${settled} von ${total} Titeln abgefragt.';
	@override String partial({required Object settled, required Object total}) => '${settled} von ${total} Titeln abgefragt. Der Rest folgt beim nächsten Öffnen der App.';
	@override String done({required Object found, required Object total}) => 'Fertig: ${found} Erscheinungsdaten für ${total} Titel gefunden.';
	@override String get releaseDates => 'Erscheinungsdaten für deine Mediathek';
	@override String get releaseDatesExplain => 'Ergänzt im Hintergrund genaue Erscheinungsdaten, damit Sortieren nach Erscheinungsdatum deine Mediathek richtig ordnen kann, auch Titel ohne Jahr. Sendet jeden Titel deiner Mediathek an TMDB.';
	@override String get intro => 'Verbinde deinen eigenen TMDB-Schlüssel, um Suchergebnisse um Genre, Bewertung und Originalsprache zu ergänzen und Vorschläge auf Basis dessen zu erhalten, was du gesehen hast. Das ist optional, und nichts ändert sich, bis du einen hinzufügst.';
	@override String get keyExplain => 'Die abgefragten Titel werden von diesem Gerät an TMDB gesendet, und an niemanden sonst. Erstelle einen kostenlosen Schlüssel in deinem TMDB-Konto unter Einstellungen, API. Der kurze Schlüssel und das lange Lesezugriffstoken funktionieren beide. Auf einem Fernseher ist es einfacher, ihn zuerst auf einem Handy oder Computer einzufügen oder einzutippen.';
	@override String get keySaved => 'TMDB-Schlüssel gespeichert';
	@override String get removeKey => 'Schlüssel entfernen';
	@override String get keyLabel => 'TMDB-API-Schlüssel';
	@override String get checking => 'Wird geprüft...';
	@override String get verify => 'Prüfen und speichern';
	@override late final _Translations$settings$metadata$errors$de errors = _Translations$settings$metadata$errors$de._(_root);
}

// Path: settings.ai
class _Translations$settings$ai$de extends Translations$settings$ai$en {
	_Translations$settings$ai$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get intro => 'Verbinde deinen eigenen Anbieter und deinen eigenen Schlüssel. Anfragen gehen direkt von diesem Gerät an den gewählten Anbieter, nie über uns, denn dazwischen gibt es keinen Server von uns. Es wird nichts gesendet, bevor du unten eine Funktion erlaubst.';
	@override String get address => 'Adresse';
	@override String get model => 'Modell';
	@override String get keyOptional => 'API-Schlüssel (optional bei einem lokalen Server)';
	@override String get key => 'API-Schlüssel';
	@override String get trying => 'Wird ausprobiert...';
	@override String get testAndSave => 'Testen und speichern';
	@override String get onNetwork => 'In deinem Netzwerk';
	@override String get keySaved => 'Schlüssel gespeichert';
	@override String get remove => 'Anbieter entfernen';
	@override String get maySend => 'Was gesendet werden darf';
	@override String get localNoConsent => 'Dieser Anbieter liegt in deinem eigenen Netzwerk, daher erreicht nichts Dritte und es ist keine Einwilligung nötig.';
	@override String sendsTo({required Object provider, required Object sends}) => 'Sendet an ${provider}: ${sends}';
	@override String allowedOn({required Object date}) => 'Erlaubt am ${date}';
	@override String get notAllowed => 'Noch nicht erlaubt. Du wirst beim ersten Mal gefragt.';
	@override String get switchOff => 'Ausschalten';
	@override String get allow => 'Erlauben';
	@override String get addAi => 'KI-Anbieter hinzufügen';
	@override String get order => 'Sie werden in dieser Reihenfolge versucht. Antwortet einer nicht, wird der nächste genutzt.';
	@override String get modelHint => 'Modell wählen oder ID eingeben';
	@override String get loadModels => 'Modelle dieses Anbieters laden';
	@override String get loadingModels => 'Wird geladen…';
	@override String modelsLoaded({required Object n}) => '${n} Modelle geladen.';
	@override String get modelsNone => 'Dieser Anbieter hat keine Modelle aufgelistet.';
}

// Path: settings.appearance
class _Translations$settings$appearance$de extends Translations$settings$appearance$en {
	_Translations$settings$appearance$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override late final _Translations$settings$appearance$palette$de palette = _Translations$settings$appearance$palette$de._(_root);
	@override String get theme => 'Design';
	@override String get accent => 'Akzentfarbe';
}

// Path: settings.section
class _Translations$settings$section$de extends Translations$settings$section$en {
	_Translations$settings$section$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get sources => 'Quellen';
	@override String get appearance => 'Darstellung';
	@override String get playback => 'Wiedergabe';
	@override String get subtitles => 'Untertitel';
	@override String get metadata => 'Metadaten';
	@override String get aiFeatures => 'KI-Funktionen';
	@override String get advancedSources => 'Erweiterte Quellen';
	@override String get transfer => 'Auf ein anderes Gerät übertragen';
	@override String get privacy => 'Datenschutz und Daten';
	@override String get about => 'Über';
	@override String get trackers => 'Wiedergabe-Tracking';
	@override String get requests => 'Anfragen';
}

// Path: settings.advanced
class _Translations$settings$advanced$de extends Translations$settings$advanced$en {
	_Translations$settings$advanced$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get dialogTitle => 'Bevor du Live-TV einschaltest';
	@override String get dialogLead => 'Du bist dabei, einen Drittanbieter mit deinen eigenen Zugangsdaten zu verbinden.';
	@override String get dialogNoContent => 'Subnext Player stellt keine Inhalte oder Anbieter bereit, hostet sie nicht und unterstützt sie nicht. Du gibst Adresse und Anmeldung an, und die App spielt ab, was diese Adresse liefert.';
	@override String get dialogRights => 'Du bist dafür verantwortlich, die Rechte an allem zu haben, womit du dich verbindest.';
	@override String get dialogLogin => 'Sie wird im sicheren Speicher dieses Geräts abgelegt und nur an die Adresse gesendet, die du eingibst.';
	@override String get pointNoContent => 'Wir stellen keinen Anbieter bereit und empfehlen keinen';
	@override String get pointRights => 'Die Rechte liegen bei dir';
	@override String get pointLogin => 'Deine Anmeldung bleibt auf diesem Gerät';
	@override String get dialogConfirm => 'Verstanden, einschalten';
	@override String get toggle => 'Live-TV über ein IPTV-Abo';
	@override String get toggleExplain => 'Fügt den Tab Live-TV hinzu und IPTV-Abos unter Quelle hinzufügen.';
	@override String get offKeeps => 'Wenn du das später ausschaltest, wird Live-TV ausgeblendet, deine Abos bleiben aber erhalten.';
}

// Path: settings.sources
class _Translations$settings$sources$de extends Translations$settings$sources$en {
	_Translations$settings$sources$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get noServers => 'Keine Plex-Server verbunden.';
	@override String get remove => 'Entfernen';
	@override String loadFailed({required Object error}) => 'Mediatheken dieses Servers konnten nicht geladen werden.\n\n${error}';
	@override String get lookForMore => 'Nach weiteren Servern suchen';
	@override String get addAnother => 'Weiteren Server hinzufügen';
	@override String get yours => 'Deiner';
	@override String get shared => 'Mit dir geteilt';
	@override String get viaRelay => 'über Relay';
	@override String plexType({required Object type}) => 'Plex-Typ: ${type}';
	@override String get changedByYou => 'von dir geändert';
	@override String get localTab => 'Lokal & Netzwerk anzeigen';
	@override String get localTabSub => 'Ein Tab auf der Startseite für Videos auf diesem Gerät und in Netzwerkfreigaben. Er schaltet sich von selbst ein, wenn du eine hinzufügst.';
}

// Path: addSource.kind
class _Translations$addSource$kind$de extends Translations$addSource$kind$en {
	_Translations$addSource$kind$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get plex => 'Plex-Server';
	@override String get plexShort => 'Mit Code verknüpfen';
	@override String get plexLong => 'Gib dieses Gerät in deinem Browser frei. Dein eigener Server und alles, was mit dir geteilt wird.';
	@override String get localFiles => 'Videos auf diesem Gerät';
	@override String get localFilesSub => 'Durchsuche deine Medienbibliothek oder wähle einen einzelnen Ordner, auf den der Zugriff bleiben soll.';
	@override String get localFilesIos => 'Spiel die Videos aus deiner Fotomediathek ab.';
	@override String get smb => 'Netzwerkfreigabe (SMB)';
	@override String get smbSub => 'Ein NAS oder eine Windows-Freigabe in deinem Heimnetz.';
	@override String get xtream => 'IPTV-Abo';
	@override String get xtreamSub => 'Der Link oder die Anmeldung, die dein Anbieter dir geschickt hat. Auch Xtream Codes genannt.';
	@override String get mediaBrowser => 'Jellyfin- oder Emby-Server';
	@override String get mediaBrowserSub => 'Dein eigener Server, mit deinem eigenen Konto.';
}

// Path: plex.errors
class _Translations$plex$errors$de extends Translations$plex$errors$en {
	_Translations$plex$errors$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String noAnswer({required Object server, required Object count}) => '„${server}“ hat unter keiner seiner ${count} angegebenen Adressen geantwortet.';
	@override String get itemGone => 'Dieser Eintrag ist nicht mehr auf dem Server.';
	@override String get noFile => 'Keine abspielbare Datei für diesen Eintrag. Quellen, die nur transkodiert abspielbar sind, werden noch nicht unterstützt.';
	@override String get notConnected => 'Nicht mit einem Plex-Server verbunden.';
}

// Path: xtream.catalogue
class _Translations$xtream$catalogue$de extends Translations$xtream$catalogue$en {
	_Translations$xtream$catalogue$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get live => 'Live-TV';
	@override String get vod => 'Filme';
	@override String get series => 'Serien';
}

// Path: xtream.errors
class _Translations$xtream$errors$de extends Translations$xtream$errors$en {
	_Translations$xtream$errors$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String status({required Object code}) => 'Der Server deines Anbieters hat mit ${code} geantwortet. Versuche es später noch einmal.';
	@override String get timeout => 'Der Server deines Anbieters hat nicht rechtzeitig geantwortet.';
	@override String get unreachable => 'Diese Adresse war nicht erreichbar. Prüfe den Link oder Serveradresse und Port.';
	@override String other({required Object type}) => 'Keine Verbindung zum Server deines Anbieters (${type}).';
	@override String get notXtream => 'Diese Adresse hat nicht wie ein IPTV-Server geantwortet. Prüfe den Link oder die Serveradresse.';
	@override String get rejected => 'Dein Anbieter hat diese Anmeldung nicht akzeptiert.';
	@override String get wrongLogin => 'Falscher Benutzername oder falsches Passwort.';
	@override String get unnamed => 'Ohne Namen';
	@override String get episode => 'Folge';
	@override String get noPassword => 'Für dieses Abo ist kein Passwort gespeichert. Entferne es und füge es erneut hinzu.';
}

// Path: xtream.series
class _Translations$xtream$series$de extends Translations$xtream$series$en {
	_Translations$xtream$series$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get title => 'Serie';
	@override String get noEpisodes => 'Dein Anbieter hat für diese Serie keine Folgen geliefert.';
	@override String season({required Object n}) => 'Staffel ${n}';
}

// Path: xtream.addLine
class _Translations$xtream$addLine$de extends Translations$xtream$addLine$en {
	_Translations$xtream$addLine$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get discardTitle => 'Eingaben verwerfen?';
	@override String get discardBody => 'Was du hier eingegeben hast, wurde nicht gespeichert.';
	@override String get discard => 'Verwerfen';
	@override String get keepEditing => 'Weiter bearbeiten';
	@override String inactive({required Object status}) => 'Laut deinem Anbieter ist dieses Abo "${status}".';
	@override String get noContent => 'Subnext Player stellt keine Inhalte oder Anbieter bereit, hostet sie nicht und unterstützt sie nicht. Du gibst Adresse und Anmeldung an, und die App spielt ab, was diese Adresse liefert.';
	@override String get host => 'Serveradresse';
	@override String get name => 'Name (optional)';
	@override String get nameHint => 'Wie du dieses Abo nennen möchtest';
	@override String get checking => 'Wird geprüft…';
	@override String get verify => 'Verbinden';
	@override String get hostHint => 'example.com:8080';
	@override String get how => 'Wie hat dein Anbieter dir die Anmeldung geschickt?';
	@override String get howHint => 'Schau in die E-Mail oder Nachricht, die du beim Abschluss bekommen hast.';
	@override String get modeLink => 'Ein langer Link';
	@override String get modeLinkSub => 'Oft M3U-Link oder Playlist-URL genannt.';
	@override String get modeLogin => 'Benutzername und Passwort';
	@override String get modeLoginSub => 'Mit einer Serveradresse wie example.com:8080. Manchmal Xtream-Codes-Anmeldung genannt.';
	@override String get modeDevice => 'Es ist schon auf einem anderen Gerät';
	@override String get modeDeviceSub => 'Schick es vom Handy, statt es hier einzutippen.';
	@override String get link => 'Link von deinem Anbieter';
	@override String get paste => 'Einfügen';
	@override String get found => 'Anmeldung in diesem Link gefunden';
	@override String get notALink => 'Das sieht nicht nach einem Link mit Anmeldung aus. Prüfe ihn oder gib die Daten selbst ein.';
	@override String get server => 'Server';
	@override String get show => 'Anzeigen';
	@override String get hide => 'Verbergen';
	@override String get defaultName => 'TV-Abo';
}

// Path: xtream.picker
class _Translations$xtream$picker$de extends Translations$xtream$picker$en {
	_Translations$xtream$picker$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get patternNone => 'Dieses Muster hat nichts gefunden.';
	@override String title({required Object catalogue}) => 'Kategorien: ${catalogue}';
	@override String get done => 'Fertig';
	@override String noMatch({required Object query}) => 'Nichts passt zu „${query}“.';
	@override String get noneChosen => 'Noch nichts ausgewählt.';
	@override String get search => 'Alle Kategorien durchsuchen';
	@override String get searchChannels => 'Sendernamen suchen';
	@override String chosen({required Object n}) => 'Ausgewählt ${n}';
	@override String get hideWords => 'Wörter ausblenden';
	@override String hideCount({required Object n}) => 'Ausgeblendet ${n}';
	@override String get pattern => 'Muster';
	@override String untickedOne({required Object name, required Object word}) => '„${name}“ abgewählt, weil „${word}“ es ausblendet.';
	@override String untickedMany({required Object n, required Object word}) => '${n} gewählte Kategorien abgewählt, die „${word}“ ausblendet.';
	@override String get showingHidden => 'Angezeigt werden die Kategorien, die deine ausgeblendeten Wörter auslassen.';
	@override String hiddenCount({required Object n}) => '${n} durch deine Wörter ausgeblendet.';
	@override String get hideAgain => 'Wieder ausblenden';
	@override String get showThem => 'Anzeigen';
	@override String get patternHint => 'Alle Kategorien auswählen oder abwählen, die zu einem Wort oder Muster passen';
	@override String get selectMatching => 'Treffer auswählen';
	@override String get deselectMatching => 'Treffer abwählen';
	@override String get groups => 'Gruppen';
	@override String get clearAll => 'Alle abwählen';
	@override String get selectAll => 'Alle auswählen';
	@override String channelsPicked({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Sender',
		other: '${n} Sender',
	);
	@override String pickedChosen({required Object n}) => '${n} ausgewählt';
	@override String categories({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Kategorie',
		other: '${n} Kategorien',
	);
	@override String get channels => 'Sender';
	@override String get scopeCategories => 'Kategorien';
	@override String get scopeChannels => 'Sender';
	@override String get fetchingChannels => 'Alle Sender deines Abos werden geladen, damit sie durchsucht werden können. Das passiert einmal, solange dieser Bildschirm offen ist, und bei einem großen Abo sind es mehrere Megabyte.';
}

// Path: xtream.channels
class _Translations$xtream$channels$de extends Translations$xtream$channels$en {
	_Translations$xtream$channels$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get done => 'Fertig';
	@override String get search => 'Diese Kategorie durchsuchen';
	@override String pickedOf({required Object picked, required Object total}) => '${picked} von ${total}';
	@override String get whole => 'Ganze Kategorie';
	@override String get selectShown => 'Angezeigte auswählen';
	@override String get clear => 'Abwählen';
	@override String get clearShown => 'Angezeigte abwählen';
	@override String get none => 'Dein Anbieter listet in dieser Kategorie keine Sender.';
	@override String allTicked({required Object n}) => 'Alle ${n} Sender gewählt. Sender, die dein Anbieter später hinzufügt, erscheinen von selbst.';
	@override String someTicked({required Object picked, required Object total}) => '${picked} von ${total} gewählt. Nur diese bleiben; später hinzugefügte Sender bleiben verborgen, bis du sie wählst.';
}

// Path: xtream.groupCheck
class _Translations$xtream$groupCheck$de extends Translations$xtream$groupCheck$en {
	_Translations$xtream$groupCheck$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get open => 'Diese Sender prüfen';
	@override String get title => 'Sender prüfen';
	@override String intro({required Object n, required Object m, required Object minutes}) => '${n} Sender in ${m} Kategorien. Jeder läuft einige Sekunden stumm, einer nach dem anderen, über die Verbindung deines Abos. Das kann dauern: etwa ${minutes} Minuten. Du kannst anhalten und später weitermachen; die Ergebnisse bleiben, bis du die App schließt.';
	@override String loading({required Object n, required Object total}) => 'Senderlisten werden gelesen, ${n} von ${total}';
	@override String loadFailed({required Object n}) => '${n} Kategorien konnten nicht gelesen werden und werden übersprungen.';
	@override String get retry => 'Erneut lesen';
	@override String get start => 'Prüfung starten';
	@override String resume({required Object n}) => 'Fortsetzen, noch ${n}';
	@override String get allDone => 'Alle Sender wurden geprüft.';
	@override String get keep => 'Nur funktionierende Sender behalten';
	@override String row({required Object ok, required Object bad, required Object left}) => '${ok} funktionieren, ${bad} nicht, ${left} offen';
	@override String get confirmTitle => 'Nur funktionierende Sender behalten?';
	@override String confirmBody({required Object kept, required Object removed, required Object dropped}) => 'Behält ${kept} funktionierende Sender und entfernt ${removed}. ${dropped} Kategorien ohne funktionierende Sender werden entfernt. Nicht vollständig geprüfte Kategorien bleiben, wie sie sind. Eine eingeschränkte Kategorie ist eine feste Liste: Sender, die dein Anbieter später hinzufügt, bleiben verborgen, bis du sie ankreuzt.';
	@override String get confirm => 'Funktionierende behalten';
	@override String get cancel => 'Abbrechen';
	@override String applied({required Object n}) => 'Funktionierende Sender behalten. ${n} Kategorien ohne welche wurden entfernt.';
	@override String get nothing => 'Nichts zu prüfen: Wähle zuerst Kategorien aus.';
}

// Path: xtream.check
class _Translations$xtream$check$de extends Translations$xtream$check$en {
	_Translations$xtream$check$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String start({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Sender prüfen',
		other: '${n} Sender prüfen',
	);
	@override String get stop => 'Prüfung beenden';
	@override String progress({required Object n, required Object total}) => 'Prüfe ${n} von ${total}';
	@override String get note => 'Jeder Sender läuft ein paar Sekunden stumm, einer nach dem anderen, über die Verbindung deines Abos.';
	@override String keepWorking({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: 'Den ${n} behalten, der geht',
		other: 'Die ${n} behalten, die gehen',
	);
	@override String works({required Object seconds}) => 'Geht · ${seconds} s';
	@override String get noPicture => 'Kein Bild';
	@override String get failed => 'Fehler';
	@override String get ended => 'Abgebrochen';
	@override String get showAll => 'Alle';
	@override String get showWorking => 'Gehen';
	@override String get showFailed => 'Gehen nicht';
	@override String play({required Object name}) => '${name} abspielen';
}

// Path: xtream.hidden
class _Translations$xtream$hidden$de extends Translations$xtream$hidden$en {
	_Translations$xtream$hidden$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get title => 'Wörter ausblenden';
	@override String get explain => 'Eine Kategorie oder ein Sender, der eines dieser Wörter als ganzes Wort enthält, wird aus den Listen ausgelassen. „UK“ blendet „UK News“ aus, aber nicht „Ukraine“. Füge eine Wortgruppe wie „south indian“ hinzu, um sie als Ganzes auszublenden. Groß- und Kleinschreibung spielt keine Rolle.';
	@override String get hint => 'Ein Land, eine Sprache, ein Wort';
	@override String get add => 'Hinzufügen';
	@override String get none => 'Noch nichts ausgeblendet.';
	@override String get tapToRemove => 'Wähle ein Wort aus, um es nicht mehr auszublenden.';
}

// Path: xtream.setup
class _Translations$xtream$setup$de extends Translations$xtream$setup$en {
	_Translations$xtream$setup$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String step({required Object n}) => 'Schritt ${n} von 3';
}

// Path: xtream.connected
class _Translations$xtream$connected$de extends Translations$xtream$connected$en {
	_Translations$xtream$connected$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get title => 'Du bist verbunden';
	@override String get status => 'Status';
	@override String get active => 'Aktiv';
	@override String get trial => 'Aktiv, Testzugang';
	@override String get ends => 'Endet';
	@override String get noEnd => 'Kein Enddatum angegeben';
	@override String get screens => 'Bildschirme gleichzeitig';
	@override String get oneScreen => 'Dein Abo spielt auf einem Bildschirm gleichzeitig. Läuft es gerade woanders, startet es hier erst, wenn das aufhört.';
	@override String liveCategories({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Senderkategorie',
		other: '${n} Senderkategorien',
	);
	@override String get available => 'Sender';
	@override String get next => 'Das ist mehr, als jemand schaut. Als Nächstes wählst du die Länder und Arten von Sendern, die du möchtest. Nur diese werden geladen.';
	@override String get choose => 'Auswählen, was du schaust';
}

// Path: xtream.watch
class _Translations$xtream$watch$de extends Translations$xtream$watch$en {
	_Translations$xtream$watch$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get title => 'Was schaust du?';
	@override String get sub => 'Wähle die Länder, die du willst. Alles andere bleibt draußen, und du kannst es jederzeit ändern.';
	@override String get languages => 'Deine Sprachen';
	@override String get languagesHint => 'Kategorien, die eine andere Sprache nennen, werden weggelassen. Solche ohne Angabe bleiben.';
	@override String get languagesHintNone => 'Wähle die Sprachen, in denen du schaust, und Kategorien in anderen Sprachen werden weggelassen. Gilt für Live-TV, Filme und Serien.';
	@override String get regions => 'Länder und Sprachen';
	@override String get kinds => 'Arten von Sendern';
	@override String more({required Object n}) => 'Alle ${n} anzeigen';
	@override String get fewer => 'Weniger anzeigen';
	@override String count({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Kategorie ausgewählt',
		other: '${n} Kategorien ausgewählt',
	);
	@override String get none => 'Wähle ein Land, eine Sprache oder eine Art von Sender.';
	@override String unplaced({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: 'Sortiert nach den Namen deines Anbieters. ${n} Kategorie passt zu keiner davon: du findest sie unter Feinabstimmung.',
		other: 'Sortiert nach den Namen deines Anbieters. ${n} Kategorien passen zu keiner davon: du findest sie unter Feinabstimmung.',
	);
	@override String get fineTune => 'Feinabstimmung';
	@override String get chips => 'Zurück zur Auswahl';
	@override String get replaceTitle => 'Deine eigene Auswahl ersetzen?';
	@override String get replaceBody => 'Du hast die Auswahl in der Feinabstimmung von Hand geändert. Das ersetzt sie durch das, was diese Auswahl erfasst.';
	@override String get replace => 'Ersetzen';
	@override String get keep => 'Meine behalten';
	@override String get next => 'Weiter';
	@override String otherLanguage({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Kategorie in einer anderen Sprache wird weggelassen: Du findest sie unter Feinabstimmung, oder füge oben ihre Sprache hinzu.',
		other: '${n} Kategorien in anderen Sprachen werden weggelassen: Du findest sie unter Feinabstimmung, oder füge oben ihre Sprache hinzu.',
	);
}

// Path: xtream.review
class _Translations$xtream$review$de extends Translations$xtream$review$en {
	_Translations$xtream$review$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get title => 'Das wirst du sehen';
	@override String get live => 'Live-TV';
	@override String get movies => 'Filme';
	@override String get series => 'Serien';
	@override String chosen({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Kategorie',
		other: '${n} Kategorien',
	);
	@override String get notAdded => 'Noch nicht hinzugefügt';
	@override String get add => 'Hinzufügen';
	@override String get change => 'Ändern';
	@override String get neverShow => 'Nie anzeigen';
	@override String get neverShowSub => 'Alles mit diesen Wörtern ausblenden';
	@override String get neverShowNone => 'Nichts ausgeblendet';
	@override String get edit => 'Bearbeiten';
	@override String get later => 'Du kannst das alles später unter Einstellungen, Erweiterte Quellen ändern.';
	@override String get open => 'Live-TV öffnen';
}

// Path: transfer.receive
class _Translations$transfer$receive$de extends Translations$transfer$receive$en {
	_Translations$transfer$receive$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String cannotSave({required Object error}) => 'Die Einstellungen konnten nicht gespeichert werden: ${error}';
	@override String get title => 'Einstellungen empfangen';
	@override String get asking => 'Das andere Gerät wird gefragt…';
	@override String get awaitingPush => 'Warte, bis das andere Gerät sendet. Stimm dort zu, wenn es fragt.';
	@override String get saving => 'Wird gespeichert…';
	@override String get waitingInstructions => 'Öffne auf dem Gerät mit deinen Einstellungen Einstellungen, Auf ein anderes Gerät übertragen, und wähle Senden. Scanne dann diesen Code.';
	@override String get scanInstructions => 'Öffne auf dem Gerät mit deinen Einstellungen Einstellungen, Auf ein anderes Gerät übertragen, und wähle Senden und dann Code anzeigen. Richte die Kamera darauf.';
	@override String get showMine => 'Stattdessen meinen Code anzeigen';
	@override String get typeInstructions => 'Öffne auf dem Gerät mit deinen Einstellungen Einstellungen, Auf ein anderes Gerät übertragen, und wähle Senden und dann Code anzeigen. Gib dann ein, was es anzeigt.';
	@override String get connect => 'Verbinden';
	@override String get review => 'Ein anderes Gerät möchte dir das hier senden. Was hier schon unter demselben Namen existiert, wird ersetzt; sonst wird nichts entfernt.';
	@override String get saveThese => 'Speichern';
	@override String get decline => 'Ablehnen';
	@override String get saved => 'Fertig. Deine Einstellungen sind auf diesem Gerät.';
}

// Path: transfer.pairing
class _Translations$transfer$pairing$de extends Translations$transfer$pairing$en {
	_Translations$transfer$pairing$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get noCamera => 'Keine Kamera? Wähle dort Code eingeben und gib ein:';
	@override String get qrLabel => 'Code zum Scannen vom anderen Gerät';
	@override String get cameraOff => 'Die Kamera ist für diese App ausgeschaltet. Gib stattdessen den Code ein oder erlaube die Kamera in den Einstellungen deines Handys.';
	@override String get cameraFailed => 'Die Kamera konnte nicht starten. Gib stattdessen den Code ein.';
	@override String get foreign => 'Das ist kein Code aus dieser App.';
	@override String get checkEntry => 'Prüfe die Adresse (etwa 192.168.1.20:41234) und den 16-stelligen Code.';
	@override String get address => 'Adresse';
	@override String get code => 'Code';
}

// Path: transfer.pane
class _Translations$transfer$pane$de extends Translations$transfer$pane$en {
	_Translations$transfer$pane$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get explain => 'Kopiere deine Quellen, Schlüssel und Einstellungen auf ein anderes Gerät im selben WLAN, damit du sie nicht noch einmal eintippen musst. Es geht direkt von einem Gerät zum anderen, verschlüsselt mit einem Code, den nur die beiden Bildschirme kennen, und das empfangende Gerät fragt, bevor es etwas speichert.';
	@override String get notCopied => 'Nicht kopiert: Plex (verknüpfe es auf dem anderen Gerät mit dessen eigenem Code), Verlauf, Favoriten und die Einwilligung für Erweiterte Quellen und KI-Funktionen, die jedes Gerät selbst einholt.';
	@override String get receive => 'Von einem anderen Gerät empfangen';
	@override String get send => 'An ein anderes Gerät senden';
}

// Path: transfer.notes
class _Translations$transfer$notes$de extends Translations$transfer$notes$en {
	_Translations$transfer$notes$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get aiLocal => 'Dein KI-Anbieter läuft auf diesem Gerät, deshalb wird er nicht gesendet. Richte ihn dort mit der Adresse dieses Geräts in deinem Netzwerk neu ein.';
	@override String get xtreamHidden => 'Die IPTV-Konten sind gespeichert, aber ausgeblendet. Schalte Erweiterte Quellen in den Einstellungen ein, um sie zu nutzen.';
	@override String get aiAsks => 'KI-Funktionen fragen, bevor sie etwas an den Anbieter senden.';
	@override String partial({required Object failed}) => 'Nicht gespeichert: ${failed}. Der Rest wurde gespeichert.';
}

// Path: transfer.send
class _Translations$transfer$send$de extends Translations$transfer$send$en {
	_Translations$transfer$send$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String cannotRead({required Object error}) => 'Die Einstellungen dieses Geräts konnten nicht gelesen werden: ${error}';
	@override String askTitle({required Object host}) => 'An ${host} senden?';
	@override String askBody({required Object summary}) => 'Ein Gerät in deinem Netzwerk hat diesen Code gescannt und fragt nach:\n\n${summary}\n\nStimm nur zu, wenn du das gerade auf diesem Gerät angefordert hast.';
	@override String get notNow => 'Nicht jetzt';
	@override String get send => 'Senden';
	@override String get title => 'Einstellungen senden';
	@override String get reading => 'Deine Einstellungen werden gelesen…';
	@override String get sending => 'Wird gesendet. Das andere Gerät fragt, bevor es etwas speichert.';
	@override String get explain => 'Kopiert das hier auf ein anderes Gerät im selben WLAN, damit du es nicht noch einmal eintippen musst. Es geht direkt dorthin und ist verschlüsselt; nichts läuft über uns.';
	@override String get nothing => 'Auf diesem Gerät ist noch nichts eingerichtet, das gesendet werden könnte.';
	@override String get proceed => 'Weiter';
	@override String get showInstead => 'Stattdessen einen Code anzeigen';
	@override String get typeInstead => 'Stattdessen den Code eingeben';
	@override String get scanInstructions => 'Öffne auf dem anderen Gerät Einstellungen, Auf ein anderes Gerät übertragen, und wähle Empfangen. Richte die Kamera auf den Code, den es anzeigt.';
	@override String get showInstructions => 'Öffne auf dem anderen Gerät Einstellungen, Auf ein anderes Gerät übertragen, und wähle Empfangen und dann Seinen Code scannen, und richte seine Kamera hierher. Du wirst gefragt, bevor etwas gesendet wird.';
	@override String get typeInstructions => 'Öffne auf dem anderen Gerät Einstellungen, Auf ein anderes Gerät übertragen, und wähle Empfangen. Gib dann ein, was es anzeigt.';
	@override String get sent => 'Gesendet. Das andere Gerät hat deine Einstellungen gespeichert.';
}

// Path: transfer.item
class _Translations$transfer$item$de extends Translations$transfer$item$en {
	_Translations$transfer$item$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get preferences => 'Einstellungen';
	@override String get preferencesSub => 'Wiedergabe- und Untertitelwahl, ausgeblendete Wörter und Platzierung in der Mediathek.';
	@override String get xtream => 'IPTV-Konten';
	@override String get xtreamSub => 'Anmeldungen und die gewählten Kategorien und Sender.';
	@override String get smb => 'Netzwerkfreigaben';
	@override String get smbSub => 'SMB-Freigaben und ihre Passwörter.';
	@override String get tmdb => 'TMDB-Schlüssel';
	@override String get tmdbSub => 'Dein eigener Schlüssel für die Filter nach Genre, Bewertung und Sprache.';
	@override String get ai => 'KI-Anbieter';
	@override String get aiSub => 'Die KI-Anbieter, die du hinzugefügt hast, mit Modellen und Schlüsseln, in der Reihenfolge, in der sie versucht werden.';
	@override String settings({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Einstellung',
		other: '${n} Einstellungen',
	);
	@override String accounts({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Konto',
		other: '${n} Konten',
	);
	@override String shares({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Freigabe',
		other: '${n} Freigaben',
	);
	@override String get notBundle => 'Das war kein Einstellungspaket.';
	@override String get newer => 'Dieses Paket stammt aus einer neueren Version der App. Aktualisiere dieses Gerät und versuch es erneut.';
	@override String get trackers => 'Wiedergabe-Tracking';
	@override String get trackersSub => 'Deine Anmeldungen bei Trakt, Simkl, AniList und MyAnimeList. Sie hier anzunehmen heißt zuzustimmen, dass auch auf diesem Gerät Gesehenes gesendet wird.';
	@override String get guides => 'TV-Guides';
	@override String get guidesSub => 'Die Guide-Adressen, die du für „Was läuft“ hinzugefügt hast. Eine Adresse kann einen Login enthalten, deshalb geht sie nur an ein Gerät, das du freigibst.';
	@override String guideCount({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Guide',
		other: '${n} Guides',
	);
	@override String services({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n,
		one: '${n} Dienst',
		other: '${n} Dienste',
	);
}

// Path: transfer.client
class _Translations$transfer$client$de extends Translations$transfer$client$en {
	_Translations$transfer$client$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get declined => 'Das andere Gerät hat die Einstellungen nicht angenommen.';
	@override String get wrongCode => 'Der Code war nicht richtig. Vergleich ihn mit dem anderen Bildschirm.';
	@override String get used => 'Das andere Gerät hat schon etwas empfangen. Öffne dort Empfangen erneut, um einen neuen Code zu bekommen.';
	@override String get tooBig => 'Das war zu viel zum Senden.';
	@override String get unreadable => 'Das andere Gerät konnte das nicht lesen.';
	@override String unexpected({required Object status}) => 'Das andere Gerät hat unerwartet geantwortet (${status}).';
	@override String get refusedToSend => 'Das andere Gerät hat dem Senden seiner Einstellungen nicht zugestimmt.';
	@override String get busy => 'Das andere Gerät antwortet bereits jemand anderem. Bitte es um einen neuen Code.';
	@override String unreachable({required Object address}) => '${address} war nicht erreichbar. Beide Geräte müssen im selben WLAN sein, und das andere muss seinen Code noch anzeigen.';
	@override String get dropped => 'Die Verbindung ist zwischendurch abgebrochen.';
	@override String noAnswer({required Object address}) => 'Keine Antwort von ${address}. Prüfe den anderen Bildschirm.';
}

// Path: mediaBrowser.errors
class _Translations$mediaBrowser$errors$de extends Translations$mediaBrowser$errors$en {
	_Translations$mediaBrowser$errors$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String signedOut({required Object server}) => '${server} akzeptiert diese Anmeldung nicht mehr. Entferne ihn unter Einstellungen, Quellen und füge ihn erneut hinzu.';
	@override String status({required Object server, required Object code}) => '${server} hat mit ${code} geantwortet.';
	@override String unreachable({required Object server}) => '${server} war nicht erreichbar. Er ist vielleicht im Ruhezustand oder nicht im Netzwerk.';
	@override String get notAServer => 'Unter dieser Adresse hat kein Jellyfin- oder Emby-Server geantwortet. Prüfe sie, auch den Port (meist 8096).';
	@override String get badAnswer => 'Der Server hat auf eine Weise geantwortet, die diese App nicht versteht.';
	@override String get wrongLogin => 'Falscher Benutzername oder falsches Passwort.';
}

// Path: trackers.errors
class _Translations$trackers$errors$de extends Translations$trackers$errors$en {
	_Translations$trackers$errors$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String unavailable({required Object service}) => '${service} war nicht erreichbar. Es wird erneut versucht.';
	@override String get denied => 'Die Anmeldung wurde abgelehnt.';
	@override String get expired => 'Dieser Code ist abgelaufen. Starte neu, um einen neuen zu bekommen.';
	@override String get badPaste => 'Das ist nicht, was die Anmeldeseite angezeigt hat. Kopiere es erneut und füge alles ein.';
}

// Path: seerr.errors
class _Translations$seerr$errors$de extends Translations$seerr$errors$en {
	_Translations$seerr$errors$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get notASeerr => 'Unter dieser Adresse hat kein Overseerr-, Jellyseerr- oder Seerr-Server geantwortet. Prüfe sie, auch den Port (meist 5055).';
	@override String get behindAccess => 'Diese Adresse liegt hinter Cloudflare Access, das die App auf eine Anmeldeseite schickt, die sie nicht nutzen kann. Der Betreiber kann eine Access-Regel hinzufügen, die /api/* umgeht, denn Seerr meldet Nutzer selbst an.';
	@override String get badKey => 'Der Server hat diesen API-Schlüssel nicht angenommen.';
	@override String get refused => 'Der Server hat diese Anmeldung nicht angenommen.';
	@override String status({required Object code}) => 'Der Server hat mit ${code} geantwortet.';
	@override String get unreachable => 'Der Anfrage-Server war nicht erreichbar.';
	@override String get signedOut => 'Der Anfrage-Server akzeptiert diese Anmeldung nicht mehr. Verbinde ihn erneut unter Einstellungen, Anfragen.';
	@override String get alreadyRequested => 'Das wurde bereits angefragt.';
}

// Path: whatsOn.guide.errors
class _Translations$whatsOn$guide$errors$de extends Translations$whatsOn$guide$errors$en {
	_Translations$whatsOn$guide$errors$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get badAddress => 'Das ist keine Webadresse.';
	@override String get alreadyAdded => 'Dieser Guide ist schon hinzugefügt.';
	@override String tooMany({required Object n}) => 'Du kannst höchstens ${n} Guides hinzufügen.';
	@override String get unreachable => 'Diese Adresse ist nicht erreichbar. Prüfe sie und deine Verbindung.';
	@override String status({required Object status}) => 'Die Adresse hat mit einem Fehler geantwortet (HTTP ${status}).';
	@override String get notAGuide => 'Diese Adresse sieht nicht nach einem XMLTV-Guide aus.';
}

// Path: settings.metadata.errors
class _Translations$settings$metadata$errors$de extends Translations$settings$metadata$errors$en {
	_Translations$settings$metadata$errors$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get rejected => 'TMDB hat diesen Schlüssel abgelehnt.';
	@override String get rateLimited => 'TMDB drosselt die Anfragen dieses Geräts.';
	@override String unreachable({required Object type}) => 'TMDB war nicht erreichbar (${type}).';
}

// Path: settings.appearance.palette
class _Translations$settings$appearance$palette$de extends Translations$settings$appearance$palette$en {
	_Translations$settings$appearance$palette$de._(TranslationsDe root) : this._root = root, super.internal(root);

	final TranslationsDe _root; // ignore: unused_field

	// Translations
	@override String get system => 'System';
	@override String get midnight => 'Mitternacht';
	@override String get slate => 'Schiefer';
	@override String get daylight => 'Tageslicht';
	@override String get amber => 'Bernstein';
}

/// The flat map containing all translations for locale <de>.
/// Only for edge cases! For simple maps, use the map function of this library.
///
/// The Dart AOT compiler has issues with very large switch statements,
/// so the map is split into smaller functions (512 entries each).
extension on TranslationsDe {
	dynamic _flatMapFunction(String path) {
		return switch (path) {
			'common.back' => 'Zurück',
			'common.tryAgain' => 'Erneut versuchen',
			'common.cancel' => 'Abbrechen',
			'common.noDrm' => 'Kein DRM. Geschützte kommerzielle Kataloge wie Netflix oder Disney+ können nicht abgespielt werden.',
			'player.shareGone' => 'Diese Freigabe ist nicht mehr eingerichtet.',
			'player.shareFileGone' => 'Diese Datei liegt nicht mehr auf der Freigabe.',
			'player.deviceFileGone' => 'Diese Datei ist nicht mehr auf diesem Gerät.',
			'player.lineGone' => 'Dieses Abo ist nicht mehr eingerichtet.',
			'player.untitledVideo' => 'Video',
			'player.untitledEpisode' => 'Folge',
			'player.untitledFilm' => 'Film',
			'player.untitledLive' => 'Live',
			'player.channelFroze' => 'Dieser Sender ist stehen geblieben und nicht zurückgekommen.',
			'player.channelNotResponding' => 'Dieser Sender antwortet nicht. Anbieter listen oft Sender, die gerade nicht senden. Versuche einen anderen oder denselben noch einmal.',
			'player.didNotStart' => 'Die Wiedergabe ist nicht gestartet. Der Server ist vielleicht ausgelastet, oder die Datei muss transkodiert werden, was noch nicht unterstützt wird.',
			'player.released' => 'Angehalten, während die App im Hintergrund war, damit die Verbindung für andere Geräte frei ist.',
			'player.rejoin' => 'Wieder einsteigen',
			'player.live' => 'LIVE',
			'player.nextAt' => ({required Object title, required Object time}) => 'Danach: ${title} um ${time}',
			'player.skipBack' => ({required Object seconds}) => '${seconds} Sekunden zurück',
			'player.skipForward' => ({required Object seconds}) => '${seconds} Sekunden vor',
			'player.pause' => 'Pause',
			'player.play' => 'Abspielen',
			'player.tracks' => 'Audio und Untertitel',
			'player.audio' => 'Audio',
			'player.subtitles' => 'Untertitel',
			'player.off' => 'Aus',
			'player.trackNumber' => ({required Object n}) => 'Spur ${n}',
			'player.upNext.title' => 'Als Nächstes',
			'player.upNext.playingIn' => ({required Object seconds}) => 'Wiedergabe in ${seconds} s',
			'player.upNext.playNow' => 'Jetzt abspielen',
			'player.stats.title' => 'Wiedergabe-Infos',
			'player.stats.show' => 'Wiedergabe-Infos zeigen',
			'player.stats.hide' => 'Wiedergabe-Infos ausblenden',
			'player.stats.waiting' => 'Warte auf den Player…',
			'player.stats.video' => 'Video',
			'player.stats.audio' => 'Audio',
			'player.stats.container' => 'Container',
			'player.stats.decoder' => 'Decoder',
			'player.stats.software' => 'Software',
			'player.stats.hardware' => ({required Object name}) => '${name}, Hardware',
			'player.stats.output' => 'Ausgabe',
			'player.stats.buffer' => 'Puffer',
			'player.stats.network' => 'Netzwerk',
			'player.stats.dropped' => 'Verworfene Bilder',
			'player.stats.droppedValue' => ({required Object output, required Object decoder}) => '${output} bei der Ausgabe, ${decoder} beim Decodieren',
			'player.stats.channels' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Kanal', other: '${n} Kanäle', ), 
			'languages.en' => 'Englisch',
			'languages.es' => 'Spanisch',
			'languages.fr' => 'Französisch',
			'languages.de' => 'Deutsch',
			'languages.it' => 'Italienisch',
			'languages.pt' => 'Portugiesisch',
			'languages.nl' => 'Niederländisch',
			'languages.sv' => 'Schwedisch',
			'languages.no' => 'Norwegisch',
			'languages.da' => 'Dänisch',
			'languages.fi' => 'Finnisch',
			'languages.pl' => 'Polnisch',
			'languages.cs' => 'Tschechisch',
			'languages.hu' => 'Ungarisch',
			'languages.ro' => 'Rumänisch',
			'languages.el' => 'Griechisch',
			'languages.ru' => 'Russisch',
			'languages.uk' => 'Ukrainisch',
			'languages.tr' => 'Türkisch',
			'languages.ar' => 'Arabisch',
			'languages.he' => 'Hebräisch',
			'languages.hi' => 'Hindi',
			'languages.bn' => 'Bengalisch',
			'languages.pa' => 'Panjabi',
			'languages.ta' => 'Tamil',
			'languages.te' => 'Telugu',
			'languages.ur' => 'Urdu',
			'languages.th' => 'Thailändisch',
			'languages.vi' => 'Vietnamesisch',
			'languages.id' => 'Indonesisch',
			'languages.zh' => 'Chinesisch',
			'languages.ja' => 'Japanisch',
			'languages.ko' => 'Koreanisch',
			'subtitleSize.small' => 'Klein',
			'subtitleSize.medium' => 'Mittel',
			'subtitleSize.large' => 'Groß',
			'units.minutes' => ({required Object m}) => '${m} Min.',
			'units.hours' => ({required Object h}) => '${h} Std.',
			'units.hoursMinutes' => ({required Object h, required Object m}) => '${h} Std. ${m} Min.',
			'units.minutesLeft' => ({required Object m}) => 'Noch ${m} Min.',
			'units.seconds' => ({required Object s}) => '${s} s',
			'downloads.empty' => 'Noch nichts heruntergeladen. Halte einen Film oder eine Folge aus deiner Plex-Mediathek gedrückt und wähle Herunterladen, dann schau es hier ohne Netz.',
			'downloads.title' => 'Downloads',
			'downloads.summary' => ({required num n, required Object size}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Eintrag · ${size} auf diesem Gerät', other: '${n} Einträge · ${size} auf diesem Gerät', ), 
			'downloads.pendingWatches' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '1 Wiedergabe von hier wartet darauf, an Plex gesendet zu werden.', other: '${n} Wiedergaben von hier warten darauf, an Plex gesendet zu werden.', ), 
			'downloads.foregroundOnly' => 'Downloads laufen weiter, solange die App geöffnet ist. Beim Schließen werden sie pausiert, und nichts bereits Gespeichertes geht verloren.',
			'downloads.downloadingBytes' => ({required Object received}) => 'Wird heruntergeladen, ${received}',
			'downloads.downloadingPercent' => ({required Object percent, required Object received, required Object total}) => 'Wird heruntergeladen: ${percent} % · ${received} von ${total}',
			'downloads.queued' => 'Wartet, bis es an der Reihe ist',
			'downloads.paused' => 'Pausiert',
			'downloads.pausedAt' => ({required Object percent}) => 'Bei ${percent} % pausiert · zum Fortsetzen auswählen',
			'downloads.failed' => ({required Object error}) => '${error} Zum erneuten Versuchen auswählen.',
			'downloads.failedUnknown' => 'Es wurde nicht fertig.',
			'downloads.deleteTitle' => 'Diesen Download löschen?',
			'downloads.cancelTitle' => 'Diesen Download abbrechen?',
			'downloads.removeBody' => ({required Object title}) => '„${title}“ wird von diesem Gerät entfernt. Auf deinem Plex-Server bleibt es erhalten.',
			'downloads.removeBodyFreeing' => ({required Object title, required Object size}) => '„${title}“ wird von diesem Gerät entfernt, dadurch werden ${size} frei. Auf deinem Plex-Server bleibt es erhalten.',
			'downloads.keepIt' => 'Behalten',
			'downloads.delete' => 'Löschen',
			'downloads.errors.serverNotConnected' => 'Dieser Server ist nicht verbunden. Verbinde ihn in den Einstellungen neu und setze dann fort.',
			'downloads.errors.sizeMismatch' => 'Die Datei hat nicht die Größe, die der Server gemeldet hat. Versuch es erneut.',
			'downloads.errors.cannotWrite' => 'Die Datei konnte nicht geschrieben werden. Vielleicht ist der Speicher des Geräts voll.',
			'downloads.errors.changedOnServer' => 'Die Datei hat sich auf dem Server geändert. Starte den Download neu.',
			'downloads.errors.refused' => 'Der Server erlaubt diesem Gerät nicht, das herunterzuladen.',
			'downloads.errors.status' => ({required Object code}) => 'Der Server hat mit ${code} geantwortet.',
			'downloads.errors.dropped' => 'Die Verbindung ist zwischendurch abgebrochen. Zum Weitermachen fortsetzen.',
			'downloads.errors.unreachable' => 'Der Server war nicht erreichbar. Prüfe die Verbindung und setze fort.',
			'downloads.errors.timeout' => 'Der Server hat zu lange nicht geantwortet.',
			'downloads.rule.off' => 'Folgen heruntergeladen halten',
			'downloads.rule.keeping' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: 'Die nächste Folge bleibt heruntergeladen', other: 'Die nächsten ${n} Folgen bleiben heruntergeladen', ), 
			'downloads.rule.explain' => 'Lädt die nächsten ungesehenen Folgen herunter und füllt sie beim Anschauen nach, solange die App geöffnet ist. Gesehene Folgen, die es heruntergeladen hat, werden entfernt.',
			'downloads.rule.choiceOff' => 'Aus',
			'downloads.rule.choice' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: 'Nächste Folge', other: 'Nächste ${n} Folgen', ), 
			'watchActions.everyEpisode' => ' (alle Folgen)',
			'watchActions.markWatched' => ({required Object scope}) => 'Als gesehen markieren${scope}',
			'watchActions.markUnwatched' => ({required Object scope}) => 'Als ungesehen markieren${scope}',
			'watchActions.download' => 'Auf dieses Gerät herunterladen',
			'watchActions.deleteDownload' => 'Download löschen',
			'watchActions.cancelDownload' => 'Download abbrechen',
			'watchActions.removeFavourite' => 'Aus Favoriten entfernen',
			'watchActions.addFavourite' => 'Zu Favoriten hinzufügen',
			'watchActions.removeResume' => 'Aus Weiterschauen entfernen',
			'watchActions.downloading' => 'Wird heruntergeladen. Siehe Tab Downloads.',
			'watchActions.markedOffline' => 'Hier als gesehen markiert. Plex erfährt es, sobald es erreichbar ist.',
			'watchActions.plexRefused' => 'Plex hat das nicht angenommen. Der Server ist vielleicht offline.',
			'watchActions.details' => 'Details',
			'show.noEpisodes' => 'Diese Serie hat keine Folgen auf dem Server.',
			'shell.library' => 'Mediathek',
			'shell.search' => 'Suche',
			'shell.downloads' => 'Downloads',
			'shell.settings' => 'Einstellungen',
			'shell.exitTitle' => 'Subnext Player beenden?',
			'shell.exit' => 'Beenden',
			'shell.stay' => 'Bleiben',
			'resume.upNext' => 'Als Nächstes',
			'resume.title' => 'Weiterschauen',
			'resume.remove' => 'Aus Weiterschauen entfernen',
			'library.sourceOn' => ({required Object name}) => 'Auf ${name}',
			'library.alsoOn' => ({required Object name}) => 'Auch auf ${name}',
			'library.placement.movies' => 'Filme',
			'library.placement.series' => 'Serien',
			'library.placement.hidden' => 'Ausgeblendet',
			'library.tab.movies' => 'Filme',
			'library.tab.series' => 'Serien',
			'library.tab.localNetwork' => 'Lokal & Netzwerk',
			'library.tab.liveTv' => 'Live-TV',
			'library.tab.emptyMovies' => 'Keine Filme auf diesem Server.',
			'library.tab.emptySeries' => 'Keine Serien auf diesem Server.',
			'library.tab.emptyLocalNetwork' => 'Noch keine Ordner oder Netzwerkfreigaben.\nGerätespeicher und SMB-Freigaben lassen sich in dieser Version nicht verbinden.',
			'library.tab.emptyLiveTv' => 'Noch kein IPTV-Abo eingerichtet.\nFüge eines unter Quelle hinzufügen hinzu.',
			'library.tab.countMovies' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Film', other: '${n} Filme', ), 
			'library.tab.countSeries' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Serie', other: '${n} Serien', ), 
			'library.tab.countItems' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Eintrag', other: '${n} Einträge', ), 
			'library.tab.countChannels' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Sender', other: '${n} Sender', ), 
			'library.serverTimeout' => ({required Object server, required Object seconds}) => '${server} hat nicht innerhalb von ${seconds} Sekunden geantwortet. Er ist vielleicht im Ruhezustand oder nicht im Netzwerk.',
			'library.allWatched' => 'In Filme ist alles gesehen.',
			'library.showAll' => 'Alle anzeigen',
			'library.noSources' => 'Noch keine Quellen verbunden.',
			'library.nothingIn' => ({required Object tab}) => 'Noch nichts in ${tab}.',
			'library.addSource' => 'Quelle hinzufügen',
			'library.sortFiltered' => ({required Object sort}) => '${sort} · Ungesehen',
			'library.sortBy' => 'Sortieren nach',
			'library.unwatchedOnly' => 'Nur ungesehene',
			'library.shelf.seeAll' => 'Alle ansehen',
			'library.shelf.titles' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Titel', other: '${n} Titel', ), 
			'library.shelf.gone' => 'Hier ist nichts mehr.',
			'library.sort.title' => 'Titel',
			'library.sort.recentlyAdded' => 'Zuletzt hinzugefügt',
			'library.sort.year' => 'Jahr',
			'library.sort.releaseDate' => 'Erscheinungsdatum',
			'library.tile.series' => 'Serie',
			'library.tile.movie' => 'Film',
			'library.tile.watched' => 'Gesehen',
			'library.tile.percentWatched' => ({required Object percent}) => '${percent} % gesehen',
			'library.tile.unwatchedEpisodes' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} ungesehene Folge', other: '${n} ungesehene Folgen', ), 
			'liveTv.group.favourites' => 'Favoriten',
			'liveTv.group.numbered' => ({required Object n}) => 'Kategorie ${n}',
			'liveTv.group.other' => 'Sonstige',
			'liveTv.nowUntil' => ({required Object title, required Object time}) => '${title} · bis ${time}',
			'liveTv.noPanel' => 'Noch kein IPTV-Abo eingerichtet.',
			'liveTv.addOne' => 'Hinzufügen',
			'liveTv.noCategories' => 'Noch keine Sender ausgewählt.\nDein Anbieter hat Zehntausende, daher lädt Subnext Player nur die, die du auswählst.',
			'liveTv.chooseCategories' => 'Kategorien auswählen',
			'liveTv.noChannels' => 'Diese Kategorien haben keine Sender geliefert.',
			'liveTv.refresh' => 'Senderliste aktualisieren',
			'liveTv.refreshFailed' => 'Die Senderliste konnte nicht aktualisiert werden. Die bisherige wird angezeigt.',
			'liveTv.noMatch' => ({required Object query}) => 'Kein Sender passt zu „${query}“.',
			'liveTv.searchHint' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Sender durchsuchen', other: '${n} Sender durchsuchen', ), 
			'liveTv.all' => 'Alle',
			'liveTv.regionOther' => 'Andere',
			'liveTv.guide.open' => 'TV-Programm',
			'liveTv.guide.channel' => 'Programm des Senders',
			'liveTv.guide.failed' => 'Das Programm dieses Senders konnte nicht geladen werden.',
			'liveTv.guide.watchLive' => 'Live ansehen',
			'liveTv.guide.catchUpDays' => ({required Object n}) => 'Dein Anbieter speichert ${n} Tage dieses Senders: vergangene Sendungen mit Markierung lassen sich von Anfang an ansehen.',
			'liveTv.guide.none' => 'Dein Anbieter hat für diesen Sender kein Programm.',
			'liveTv.guide.noneShort' => 'Kein Programm',
			'liveTv.guide.onNow' => 'Läuft jetzt',
			'liveTv.guide.watchFromStart' => 'Von Anfang an',
			'liveTv.guide.earlier' => 'Früher',
			'liveTv.guide.later' => 'Später',
			'ai.picks.yourProvider' => 'deinen Anbieter',
			'ai.picks.ask' => 'Was soll ich schauen?',
			'ai.picks.askExplain' => ({required Object provider}) => 'Lass ${provider} aus deiner eigenen Mediathek auswählen.',
			'ai.picks.pickedBy' => 'Für dich ausgewählt von ',
			'ai.picks.updating' => 'Wird aktualisiert',
			'ai.picks.again' => 'Noch mal',
			'ai.picks.preparing' => 'Deine Vorschläge werden vorbereitet...',
			'ai.search.asking' => ({required Object provider}) => '${provider} wird gefragt...',
			'ai.search.searching' => ({required Object searched, required Object covered}) => 'Deine Mediathek wird durchsucht... ${searched} von ${covered} Titeln',
			'ai.search.emptyLibrary' => 'In deiner Mediathek gibt es noch nichts zu durchsuchen.',
			'ai.search.notFound' => ({required Object total}) => 'Das Modell hat unter ${total} Titeln nichts Passendes gefunden. Beschreib es mal anders.',
			'ai.search.notFoundFirst' => ({required Object covered, required Object total}) => 'Das Modell hat unter den ersten ${covered} von ${total} Titeln nichts Passendes gefunden. Beschreib es mal anders.',
			'ai.search.stillSearching' => ({required Object searched, required Object covered}) => 'Suche läuft noch: ${searched} von ${covered} Titeln',
			'ai.search.searchedFirst' => ({required Object covered, required Object total}) => 'Die ersten ${covered} von ${total} Titeln wurden durchsucht',
			'ai.search.pickedFor' => ({required Object provider, required Object query}) => 'Von ${provider} ausgewählt für „${query}“',
			'ai.search.searchAgain' => 'Erneut suchen',
			'ai.search.partsFailed' => ({required Object failed, required Object parts}) => '${failed} von ${parts} Teilen konnten nicht durchsucht werden, daher wurde ein Teil deiner Mediathek nicht angesehen. Der Anbieter begrenzt vielleicht die Anfragen',
			'ai.presetOther' => 'Andere',
			'ai.hintOpenRouter' => 'Standard ist der kostenlose Router von OpenRouter, der pro Anfrage ein kostenloses Modell wählt. „Modelle laden“ listet den Rest, kostenlose zuerst.',
			'ai.hintGemini' => 'Hol dir einen Schlüssel in Google AI Studio und wähle dann mit „Modelle laden“ eines aus. Mit Gemini kann Was läuft selbst bei Google suchen, wenn kein TV-Guide hinzugefügt ist.',
			'ai.hintNvidia' => 'Hol dir einen Schlüssel auf build.nvidia.com. Standard ist ein kostenloses Nemotron-Modell; „Modelle laden“ listet den Rest. Kostenlose gehostete Modelle haben Nutzungsgrenzen und antworten manchmal langsam.',
			'ai.hintOllama' => 'Verwende die Adresse deines Computers in diesem Netzwerk, zum Beispiel http://192.168.1.20:11434/v1. Nichts verlässt dein Netzwerk.',
			'ai.hintCustom' => 'Jeder Dienst, der das Chat-Format von OpenAI spricht.',
			'ai.feature.naturalSearch' => 'Suche in natürlicher Sprache',
			'ai.feature.naturalSearchSends' => 'Dein Suchtext sowie die Titel und Jahre in deiner Mediathek.',
			'ai.feature.naturalSearchTiming' => 'Eine große Mediathek wird in mehreren Anfragen mit je einigen hundert Titeln gesendet, eine Suche stellt also mehr als eine.',
			'ai.feature.recommendations' => 'Empfehlungen',
			'ai.feature.recommendationsSends' => 'Die Filme, die du zuletzt gesehen hast, sowie Titel und Jahre dessen, was du in deiner Mediathek noch nicht gesehen hast.',
			'ai.feature.recommendationsTiming' => 'Vorschläge werden kurz nach dem Öffnen der App im Hintergrund vorbereitet, aber nur, wenn sich geändert hat, was du gesehen hast, oder sie älter als einen Tag sind, also nicht bei jedem Start.',
			'ai.feature.whatsOn' => 'Was läuft',
			'ai.feature.whatsOnSends' => 'Die Namen der Sender in deinem TV-Guide und deiner eigenen Sender, die dazu passen könnten, damit gewählt werden kann, welche von deinen sie ausstrahlen. Mit Gemini und ohne Guide auch dein Suchtext, den Google durchsucht. Sonst nichts über deine Sender oder Quellen.',
			'ai.errors.ranOutThinking' => 'Dem Modell ist beim Nachdenken der Platz für die Antwort ausgegangen, und es hat nie geantwortet. Ein Modell, das nicht erst „nachdenkt“, funktioniert besser.',
			'ai.errors.empty' => 'Das Modell hat eine leere Antwort geschickt.',
			'ai.errors.rejectedKey' => ({required Object suffix}) => 'Der Anbieter hat diesen Schlüssel abgelehnt${suffix}.',
			'ai.errors.noCredit' => ({required Object suffix}) => 'Der Anbieter meldet, dass dieses Konto kein Guthaben mehr hat${suffix}.',
			'ai.errors.unknownModel' => ({required Object suffix}) => 'Der Anbieter kennt dieses Modell oder diese Adresse nicht${suffix}.',
			'ai.errors.rateLimited' => ({required Object suffix}) => 'Der Anbieter drosselt diesen Schlüssel. Versuch es gleich noch einmal${suffix}.',
			'ai.errors.serverError' => ({required Object status, required Object suffix}) => 'Beim Anbieter ist ein Problem aufgetreten (HTTP ${status})${suffix}.',
			'ai.errors.timeout' => 'Der Anbieter hat zu lange nicht geantwortet.',
			'ai.errors.unreachable' => 'Der Anbieter war nicht erreichbar. Prüfe die Adresse.',
			'ai.errors.failed' => ({required Object suffix}) => 'Die Anfrage ist fehlgeschlagen${suffix}.',
			'ai.errors.failedStatus' => ({required Object status, required Object suffix}) => 'Die Anfrage ist fehlgeschlagen (HTTP ${status})${suffix}.',
			'ai.errors.fillIn' => 'Gib die Adresse und das Modell an.',
			'ai.errors.needsKey' => 'Dieser Anbieter braucht einen API-Schlüssel.',
			'ai.errors.notSetUp' => 'Es ist kein KI-Anbieter eingerichtet.',
			'ai.errors.searchOff' => 'Die Suche in natürlicher Sprache ist für diesen Anbieter ausgeschaltet.',
			'ai.errors.searchFailed' => 'Die Suche ist fehlgeschlagen.',
			'ai.errors.noSignal' => 'Schau zuerst einen Film, damit es etwas gibt, worauf Vorschläge aufbauen können.',
			'ai.errors.noPicks' => 'Das Modell hat diesmal nichts ausgewählt.',
			'ai.errors.alreadyAdded' => 'Dieser Anbieter mit diesem Modell ist schon eingerichtet.',
			'ai.consentTitle' => ({required Object provider}) => 'Daten an ${provider} senden?',
			'ai.consentBody' => ({required Object feature, required Object provider, required Object sends}) => '${feature} sendet Folgendes an ${provider}: ${sends}',
			'ai.consentTail' => 'Es geht direkt von diesem Gerät dorthin, nie über uns. Du kannst das in Einstellungen, KI-Funktionen wieder ausschalten.',
			'ai.notNow' => 'Nicht jetzt',
			'ai.allow' => 'Erlauben',
			'search.filters.decadeOldest' => ({required Object decade}) => '${decade}er und früher',
			'search.filters.decade' => ({required Object decade}) => '${decade}er',
			'search.filters.type' => 'Art',
			'search.filters.movies' => 'Filme',
			'search.filters.series' => 'Serien',
			'search.filters.source' => 'Quelle',
			'search.filters.unknownSource' => 'Unbekannte Quelle',
			'search.filters.year' => 'Jahr',
			'search.filters.language' => 'Sprache',
			'search.filters.languageNote' => 'Aus IPTV-Kategorienamen erraten. Plex-Titel haben hier keine Sprache.',
			'search.filters.genre' => 'Genre',
			'search.filters.rating' => 'Bewertung',
			'search.filters.ratingNote' => 'TMDB-Nutzerbewertung von 10. Titel ohne TMDB-Bewertung werden ausgelassen.',
			'search.filters.originalLanguage' => 'Originalsprache',
			'search.filters.originalLanguageNote' => 'Die Sprache, in der der Titel gedreht wurde, laut TMDB. Eine synchronisierte Fassung behält hier ihre Originalsprache.',
			'search.filters.clear' => 'Zurücksetzen',
			'search.filters.noMatches' => 'Nichts passt zu diesen Filtern.',
			'search.filters.clearAll' => 'Filter zurücksetzen',
			'search.filters.chip' => ({required Object label, required Object value}) => '${label}: ${value}',
			'search.filters.any' => 'Beliebig',
			'search.hint' => 'Deine Quellen durchsuchen',
			'search.prompt' => 'Durchsuche Filme und Serien auf deinem Server.',
			'search.keepTyping' => 'Weiter tippen…',
			'search.noMatch' => ({required Object query}) => 'Nichts passt zu „${query}“.',
			'search.backToResults' => 'Zurück zu den Ergebnissen',
			'search.askAi' => 'KI fragen',
			'search.becauseYouWatched' => 'Weil du gesehen hast: ',
			'whatsOn.chip' => 'Was läuft',
			'whatsOn.searching' => 'Wird gesucht…',
			'whatsOn.nothingFound' => ({required Object query}) => 'Zu "${query}" wurde nichts gefunden.',
			'whatsOn.noTimes' => ({required Object query}) => 'Zu „${query}“ gab es Seiten, aber keine nannte Zeit und Sender für eine kommende Ausstrahlung.',
			'whatsOn.why.unreadable' => 'Die Antwort der KI war nicht lesbar.',
			'whatsOn.why.noneListed' => 'Die KI fand auf diesen Seiten keine kommende Ausstrahlung mit Zeit und Sender.',
			'whatsOn.why.dropped' => ({required Object n, required Object reasons}) => 'Die KI nannte ${n}, und die Prüfungen ließen sie weg: ${reasons}.',
			'whatsOn.why.missing' => ({required Object n}) => '${n} ohne Sender',
			'whatsOn.why.noZone' => ({required Object n}) => '${n} ohne Zeitzone',
			'whatsOn.why.badTime' => ({required Object n}) => '${n} mit unmöglicher Zeit',
			'whatsOn.why.noSource' => ({required Object n}) => '${n} nicht von einer gefundenen Seite',
			'whatsOn.why.over' => ({required Object n}) => '${n} schon vorbei oder lange begonnen',
			'whatsOn.why.tooFar' => ({required Object n}) => '${n} mehr als einen Monat entfernt',
			'whatsOn.lookedUp' => ({required Object time}) => 'Online gefunden um ${time}. Die Zeiten stammen von den verlinkten Seiten; prüfe sie, bevor du dich darauf verlässt.',
			'whatsOn.checkLocal' => 'Das ist die landesweite Zeit. Dein lokaler Sender zeigt es vielleicht zu einer anderen Zeit, schau ins lokale Programm.',
			'whatsOn.foundOn' => ({required Object site}) => 'Gefunden auf ${site}',
			'whatsOn.onYourChannels' => 'AUF DEINEN SENDERN',
			'whatsOn.noBrowser' => 'Für diese Seite konnte kein Browser geöffnet werden.',
			'whatsOn.groundedBy' => 'Mit Google gesucht',
			'whatsOn.startedAgo' => ({required Object n}) => 'hat vor ${n} Min. begonnen',
			'whatsOn.mayBeOver' => ({required Object n}) => 'hat vor ${n} Min. begonnen, vielleicht vorbei',
			'whatsOn.inMinutes' => ({required Object n}) => 'in ${n} Min.',
			'whatsOn.inHours' => ({required Object n}) => 'in ${n} Std.',
			'whatsOn.inDays' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: 'in ${n} Tag', other: 'in ${n} Tagen', ), 
			'whatsOn.errors.notSetUp' => 'Was läuft braucht eine TV-Guide-Adresse oder Google Gemini als KI-Anbieter unter Einstellungen, KI-Funktionen.',
			'whatsOn.errors.notAllowed' => 'Was läuft ist unter Einstellungen, KI-Funktionen ausgeschaltet.',
			'whatsOn.guide.title' => 'TV-Guide für Was läuft',
			'whatsOn.guide.intro' => 'Was läuft liest kommende Sendungen aus einem XMLTV-Guide, den du hinzufügst (eine .xml- oder .xml.gz-Adresse). Die App liefert keinen mit. Die Zeiten stammen aus dem Guide, die Suche läuft auf diesem Gerät.',
			'whatsOn.guide.addressLabel' => 'Guide-Adresse',
			'whatsOn.guide.size' => 'Ein landesweiter Guide kann zig Megabyte groß sein. Er wird hier geladen und alle paar Stunden aktualisiert, also nutze WLAN.',
			'whatsOn.guide.add' => 'Prüfen und hinzufügen',
			'whatsOn.guide.checking' => 'Wird geprüft…',
			'whatsOn.guide.remove' => 'Entfernen',
			'whatsOn.guide.credit' => 'Aus deinem TV-Guide',
			'whatsOn.guide.fromYourGuide' => 'Aus deinem TV-Guide',
			'whatsOn.guide.lookedUp' => ({required Object time}) => 'Um ${time} aus deinem TV-Guide gelesen. Guides ändern sich; prüfe eine Zeit, bevor du dich darauf verlässt.',
			'whatsOn.guide.onYourChannelsAi' => 'AUF DEINEN SENDERN (VON KI GEWÄHLT)',
			'whatsOn.guide.errors.badAddress' => 'Das ist keine Webadresse.',
			'whatsOn.guide.errors.alreadyAdded' => 'Dieser Guide ist schon hinzugefügt.',
			'whatsOn.guide.errors.tooMany' => ({required Object n}) => 'Du kannst höchstens ${n} Guides hinzufügen.',
			'whatsOn.guide.errors.unreachable' => 'Diese Adresse ist nicht erreichbar. Prüfe sie und deine Verbindung.',
			'whatsOn.guide.errors.status' => ({required Object status}) => 'Die Adresse hat mit einem Fehler geantwortet (HTTP ${status}).',
			'whatsOn.guide.errors.notAGuide' => 'Diese Adresse sieht nicht nach einem XMLTV-Guide aus.',
			'whatsOn.guide.fromAccount' => ({required Object name}) => '${name} hat ein eigenes TV-Programm',
			'whatsOn.guide.fromAccountNote' => 'Es kann groß sein: bei einem Anbieter über 250 MB, geladen bei der ersten Suche in Was läuft und auf diesem Gerät gespeichert. Am besten im WLAN hinzufügen.',
			'whatsOn.guide.useAccount' => 'Dieses Programm verwenden',
			'whatsOn.chooseChannel' => 'Auf welchem Sender öffnen?',
			'whatsOn.noChannelOfYours' => 'Keiner deiner Sender zeigt das. Prüfe, ob die Kategorie dieses Senders in Live-TV ausgewählt ist.',
			'whatsOn.stillMatching' => 'Wird noch mit deinen Sendern abgeglichen…',
			'settings.about.versionLoading' => 'Version …',
			'settings.about.version' => ({required Object version, required Object build}) => 'Version ${version} (${build})',
			'settings.about.privacyPolicy' => 'Datenschutzerklärung',
			'settings.about.privacySummary' => 'Kein Konto, kein eigener Server und keine Analyse. Die vollständige Erklärung steht unter:',
			'settings.about.licences' => 'Open-Source-Lizenzen',
			'settings.privacy.summary' => 'Subnext Player hat keinen eigenen Server und keine Analyse. Was es speichert, bleibt auf diesem Gerät, und Daten gehen nur an die Quellen, an TMDB und an den KI-Anbieter, die du selbst verbindest.',
			'settings.privacy.cachedData' => 'Zwischengespeicherte Daten',
			'settings.privacy.cachedExplain' => 'Deine Mediathekslisten, TMDB-Abfragen und KI-Vorschläge werden gespeichert, damit die App schnell öffnet. Alte Einträge löschen sich selbst, nach 30 Tagen bei einer Mediathek und nach 90 bei einer Abfrage, und die Daten einer Quelle verschwinden, wenn du sie entfernst. Jetzt zu leeren lässt deine Quellen, Schlüssel, Einstellungen und deinen Verlauf unberührt, und alles wird bei Bedarf neu geladen.',
			'settings.privacy.clearing' => 'Wird geleert...',
			'settings.privacy.clear' => 'Zwischenspeicher leeren',
			'settings.privacy.cleared' => 'Geleert. Deine Mediathek wird neu geladen.',
			'settings.playback.skip' => 'Zurück- und vorspringen',
			'settings.playback.skipExplain' => 'Die Sprungtasten, die Vor- und Rückspultasten einer Fernbedienung und der erste Schritt beim Bewegen auf der Zeitleiste.',
			'settings.playback.audioLanguage' => 'Bevorzugte Audiosprache',
			'settings.playback.audioLanguageExplain' => 'Wird verwendet, wenn eine Datei mehr als eine Audiospur hat. Sonst läuft die Standardspur der Datei.',
			'settings.playback.fileDefault' => 'Standard der Datei',
			'settings.playback.showSubtitles' => 'Untertitel anzeigen',
			'settings.playback.showSubtitlesExplain' => 'Einschalten, wenn eine Datei welche hat. Im Player kannst du jederzeit wechseln.',
			'settings.playback.subtitleLanguage' => 'Bevorzugte Untertitelsprache',
			'settings.playback.subtitleLanguageExplain' => 'Hat eine Datei keine Untertitel in dieser Sprache, werden keine angezeigt.',
			'settings.playback.any' => 'Beliebig',
			'settings.playback.size' => 'Größe',
			'settings.playback.sizeExplain' => 'Für Textuntertitel wie SRT und ASS.',
			'settings.metadata.consent' => 'Dabei wird bei TMDB das Erscheinungsdatum jedes Films und jeder Serie in deiner Mediathek abgefragt, im Hintergrund und immer nur ein paar auf einmal. Dazu wird von jedem der Titel (und das Jahr, falls vorhanden) von diesem Gerät an TMDB gesendet, und an niemanden sonst, nicht nur die, nach denen du suchst. Außerdem werden Genre und Bewertung für die Filter ergänzt. Die Ergebnisse bleiben 90 Tage auf diesem Gerät, und bereits abgefragte Titel werden nicht noch einmal abgefragt.\n\nDu kannst das jederzeit ausschalten. Wenn du deinen TMDB-Schlüssel entfernst, wird es ebenfalls ausgeschaltet.',
			'settings.metadata.consentTitle' => 'Titel deiner Mediathek an TMDB senden?',
			'settings.metadata.notNow' => 'Nicht jetzt',
			'settings.metadata.lookThemUp' => 'Abfragen',
			'settings.metadata.waiting' => 'Warte, bis deine Mediathek geladen ist.',
			'settings.metadata.stopped' => 'Pausiert: TMDB antwortet nicht mehr. Es geht beim nächsten Öffnen der App weiter, und was gefunden wurde, bleibt erhalten.',
			'settings.metadata.running' => ({required Object settled, required Object total}) => '${settled} von ${total} Titeln abgefragt.',
			'settings.metadata.partial' => ({required Object settled, required Object total}) => '${settled} von ${total} Titeln abgefragt. Der Rest folgt beim nächsten Öffnen der App.',
			'settings.metadata.done' => ({required Object found, required Object total}) => 'Fertig: ${found} Erscheinungsdaten für ${total} Titel gefunden.',
			'settings.metadata.releaseDates' => 'Erscheinungsdaten für deine Mediathek',
			'settings.metadata.releaseDatesExplain' => 'Ergänzt im Hintergrund genaue Erscheinungsdaten, damit Sortieren nach Erscheinungsdatum deine Mediathek richtig ordnen kann, auch Titel ohne Jahr. Sendet jeden Titel deiner Mediathek an TMDB.',
			'settings.metadata.intro' => 'Verbinde deinen eigenen TMDB-Schlüssel, um Suchergebnisse um Genre, Bewertung und Originalsprache zu ergänzen und Vorschläge auf Basis dessen zu erhalten, was du gesehen hast. Das ist optional, und nichts ändert sich, bis du einen hinzufügst.',
			'settings.metadata.keyExplain' => 'Die abgefragten Titel werden von diesem Gerät an TMDB gesendet, und an niemanden sonst. Erstelle einen kostenlosen Schlüssel in deinem TMDB-Konto unter Einstellungen, API. Der kurze Schlüssel und das lange Lesezugriffstoken funktionieren beide. Auf einem Fernseher ist es einfacher, ihn zuerst auf einem Handy oder Computer einzufügen oder einzutippen.',
			'settings.metadata.keySaved' => 'TMDB-Schlüssel gespeichert',
			'settings.metadata.removeKey' => 'Schlüssel entfernen',
			'settings.metadata.keyLabel' => 'TMDB-API-Schlüssel',
			'settings.metadata.checking' => 'Wird geprüft...',
			'settings.metadata.verify' => 'Prüfen und speichern',
			'settings.metadata.errors.rejected' => 'TMDB hat diesen Schlüssel abgelehnt.',
			'settings.metadata.errors.rateLimited' => 'TMDB drosselt die Anfragen dieses Geräts.',
			'settings.metadata.errors.unreachable' => ({required Object type}) => 'TMDB war nicht erreichbar (${type}).',
			'settings.ai.intro' => 'Verbinde deinen eigenen Anbieter und deinen eigenen Schlüssel. Anfragen gehen direkt von diesem Gerät an den gewählten Anbieter, nie über uns, denn dazwischen gibt es keinen Server von uns. Es wird nichts gesendet, bevor du unten eine Funktion erlaubst.',
			'settings.ai.address' => 'Adresse',
			'settings.ai.model' => 'Modell',
			'settings.ai.keyOptional' => 'API-Schlüssel (optional bei einem lokalen Server)',
			'settings.ai.key' => 'API-Schlüssel',
			'settings.ai.trying' => 'Wird ausprobiert...',
			'settings.ai.testAndSave' => 'Testen und speichern',
			'settings.ai.onNetwork' => 'In deinem Netzwerk',
			'settings.ai.keySaved' => 'Schlüssel gespeichert',
			'settings.ai.remove' => 'Anbieter entfernen',
			'settings.ai.maySend' => 'Was gesendet werden darf',
			'settings.ai.localNoConsent' => 'Dieser Anbieter liegt in deinem eigenen Netzwerk, daher erreicht nichts Dritte und es ist keine Einwilligung nötig.',
			'settings.ai.sendsTo' => ({required Object provider, required Object sends}) => 'Sendet an ${provider}: ${sends}',
			'settings.ai.allowedOn' => ({required Object date}) => 'Erlaubt am ${date}',
			'settings.ai.notAllowed' => 'Noch nicht erlaubt. Du wirst beim ersten Mal gefragt.',
			'settings.ai.switchOff' => 'Ausschalten',
			'settings.ai.allow' => 'Erlauben',
			'settings.ai.addAi' => 'KI-Anbieter hinzufügen',
			'settings.ai.order' => 'Sie werden in dieser Reihenfolge versucht. Antwortet einer nicht, wird der nächste genutzt.',
			'settings.ai.modelHint' => 'Modell wählen oder ID eingeben',
			'settings.ai.loadModels' => 'Modelle dieses Anbieters laden',
			'settings.ai.loadingModels' => 'Wird geladen…',
			'settings.ai.modelsLoaded' => ({required Object n}) => '${n} Modelle geladen.',
			'settings.ai.modelsNone' => 'Dieser Anbieter hat keine Modelle aufgelistet.',
			'settings.appearance.palette.system' => 'System',
			'settings.appearance.palette.midnight' => 'Mitternacht',
			'settings.appearance.palette.slate' => 'Schiefer',
			'settings.appearance.palette.daylight' => 'Tageslicht',
			'settings.appearance.palette.amber' => 'Bernstein',
			'settings.appearance.theme' => 'Design',
			'settings.appearance.accent' => 'Akzentfarbe',
			'settings.section.sources' => 'Quellen',
			'settings.section.appearance' => 'Darstellung',
			'settings.section.playback' => 'Wiedergabe',
			'settings.section.subtitles' => 'Untertitel',
			'settings.section.metadata' => 'Metadaten',
			'settings.section.aiFeatures' => 'KI-Funktionen',
			'settings.section.advancedSources' => 'Erweiterte Quellen',
			'settings.section.transfer' => 'Auf ein anderes Gerät übertragen',
			'settings.section.privacy' => 'Datenschutz und Daten',
			'settings.section.about' => 'Über',
			'settings.section.trackers' => 'Wiedergabe-Tracking',
			'settings.section.requests' => 'Anfragen',
			'settings.advanced.dialogTitle' => 'Bevor du Live-TV einschaltest',
			'settings.advanced.dialogLead' => 'Du bist dabei, einen Drittanbieter mit deinen eigenen Zugangsdaten zu verbinden.',
			'settings.advanced.dialogNoContent' => 'Subnext Player stellt keine Inhalte oder Anbieter bereit, hostet sie nicht und unterstützt sie nicht. Du gibst Adresse und Anmeldung an, und die App spielt ab, was diese Adresse liefert.',
			'settings.advanced.dialogRights' => 'Du bist dafür verantwortlich, die Rechte an allem zu haben, womit du dich verbindest.',
			'settings.advanced.dialogLogin' => 'Sie wird im sicheren Speicher dieses Geräts abgelegt und nur an die Adresse gesendet, die du eingibst.',
			'settings.advanced.pointNoContent' => 'Wir stellen keinen Anbieter bereit und empfehlen keinen',
			'settings.advanced.pointRights' => 'Die Rechte liegen bei dir',
			'settings.advanced.pointLogin' => 'Deine Anmeldung bleibt auf diesem Gerät',
			'settings.advanced.dialogConfirm' => 'Verstanden, einschalten',
			'settings.advanced.toggle' => 'Live-TV über ein IPTV-Abo',
			'settings.advanced.toggleExplain' => 'Fügt den Tab Live-TV hinzu und IPTV-Abos unter Quelle hinzufügen.',
			'settings.advanced.offKeeps' => 'Wenn du das später ausschaltest, wird Live-TV ausgeblendet, deine Abos bleiben aber erhalten.',
			'settings.sources.noServers' => 'Keine Plex-Server verbunden.',
			'settings.sources.remove' => 'Entfernen',
			'settings.sources.loadFailed' => ({required Object error}) => 'Mediatheken dieses Servers konnten nicht geladen werden.\n\n${error}',
			'settings.sources.lookForMore' => 'Nach weiteren Servern suchen',
			'settings.sources.addAnother' => 'Weiteren Server hinzufügen',
			'settings.sources.yours' => 'Deiner',
			'settings.sources.shared' => 'Mit dir geteilt',
			'settings.sources.viaRelay' => 'über Relay',
			'settings.sources.plexType' => ({required Object type}) => 'Plex-Typ: ${type}',
			'settings.sources.changedByYou' => 'von dir geändert',
			'settings.sources.localTab' => 'Lokal & Netzwerk anzeigen',
			'settings.sources.localTabSub' => 'Ein Tab auf der Startseite für Videos auf diesem Gerät und in Netzwerkfreigaben. Er schaltet sich von selbst ein, wenn du eine hinzufügst.',
			'onboarding.tagline' => 'Spiel ab, was deine verbundenen Quellen bieten.',
			'onboarding.blurb' => 'Subnext Player spielt aus Quellen ab, die du selbst verbindest: einem Plex-Server, einem NAS zu Hause oder lokalen Dateien, oder optional einem IPTV-Anbieter oder einer Playlist. Wir hosten keine Inhalte.',
			'onboarding.localDesktop' => 'Dateien auf diesem PC oder ein Ordner auf einem NAS zu Hause oder einer SMB-Freigabe.',
			'onboarding.localTv' => 'Ein Ordner auf einem NAS zu Hause oder einer SMB-Freigabe.',
			'onboarding.local' => 'Videos auf diesem Gerät oder ein Ordner auf einem NAS zu Hause oder einer SMB-Freigabe.',
			'onboarding.plexTv' => 'Melde dich auf diesem Fernseher mit deinem eigenen Konto an.',
			'onboarding.plex' => 'Deine persönliche Mediathek, mit deinem eigenen Konto.',
			'onboarding.advancedTv' => 'Standardmäßig aus. In den Einstellungen einschalten.',
			'onboarding.advanced' => 'Standardmäßig aus. Unter Quelle hinzufügen oder in den Einstellungen einschalten, um ein IPTV-Abo zu nutzen.',
			'onboarding.localTitle' => 'Lokal & Netzwerk',
			'onboarding.advancedTitle' => 'Erweiterte Quellen',
			'onboarding.addFirst' => 'Erste Quelle hinzufügen',
			'onboarding.notNow' => 'Nicht jetzt',
			'onboarding.connect' => 'Quelle verbinden',
			'onboarding.addSource' => 'Quelle hinzufügen',
			'onboarding.okKey' => 'OK',
			'onboarding.toSelect' => 'zum Auswählen',
			'addSource.privacy' => 'Zugangsdaten bleiben auf diesem Gerät. Nichts wird an uns gesendet: Es gibt kein Konto und keinen Server dazwischen.',
			'addSource.kind.plex' => 'Plex-Server',
			'addSource.kind.plexShort' => 'Mit Code verknüpfen',
			'addSource.kind.plexLong' => 'Gib dieses Gerät in deinem Browser frei. Dein eigener Server und alles, was mit dir geteilt wird.',
			'addSource.kind.localFiles' => 'Videos auf diesem Gerät',
			'addSource.kind.localFilesSub' => 'Durchsuche deine Medienbibliothek oder wähle einen einzelnen Ordner, auf den der Zugriff bleiben soll.',
			'addSource.kind.localFilesIos' => 'Spiel die Videos aus deiner Fotomediathek ab.',
			'addSource.kind.smb' => 'Netzwerkfreigabe (SMB)',
			'addSource.kind.smbSub' => 'Ein NAS oder eine Windows-Freigabe in deinem Heimnetz.',
			'addSource.kind.xtream' => 'IPTV-Abo',
			'addSource.kind.xtreamSub' => 'Der Link oder die Anmeldung, die dein Anbieter dir geschickt hat. Auch Xtream Codes genannt.',
			'addSource.kind.mediaBrowser' => 'Jellyfin- oder Emby-Server',
			'addSource.kind.mediaBrowserSub' => 'Dein eigener Server, mit deinem eigenen Konto.',
			'addSource.copyFromDevice' => 'Von einem anderen Gerät kopieren',
			'addSource.copyFromDeviceSub' => 'Schon auf deinem Handy eingerichtet? Schick es hierher, statt alles neu einzutippen.',
			'addSource.title' => 'Quelle hinzufügen',
			'addSource.advanced' => 'Erweiterte Quellen',
			'addSource.or' => 'Oder',
			'addSource.advancedHint' => 'Hast du ein IPTV-Abo?',
			'addSource.advancedSetUp' => 'Live-TV einrichten',
			'addSource.sourceType' => 'Art der Quelle',
			'addSource.plexRail' => 'Mit einem Code verknüpfen',
			'addSource.pcFiles' => 'Dateien auf diesem PC',
			'addSource.pcFilesSub' => 'Ordner auswählen',
			'addSource.smbRail' => 'NAS oder Windows-Freigabe',
			'addSource.copyRail' => 'Vom Handy aus senden',
			'addSource.keystore' => 'Zugangsdaten werden im Schlüsselspeicher des Geräts abgelegt, nie in der Datenbank der App.',
			'addSource.pick' => 'Wähle zum Start eine Art von Quelle.',
			'plex.connected' => 'Plex verbunden.',
			'plex.connectedTo' => ({required Object name}) => 'Mit ${name} verbunden.',
			'plex.opening' => 'Verbunden. Deine Mediathek wird geöffnet…',
			'plex.connect' => 'Mit Plex verbinden',
			'plex.explain' => 'Subnext Player spielt ab, was dein eigener Plex-Server bereits hat. Es wird nichts hochgeladen, und deine Kontodaten erreichen niemanden außer Plex.',
			'plex.contacting' => 'Plex wird kontaktiert…',
			'plex.enterCode' => ({required Object link}) => 'Öffne auf einem beliebigen Gerät ${link} und gib ein:',
			'plex.linkNoBrowser' => ({required Object link}) => 'Auf diesem Gerät lässt sich ${link} nicht öffnen. Öffne es auf einem anderen Gerät.',
			'plex.signInBrowser' => 'Mit Plex anmelden',
			'plex.useCode' => 'Stattdessen einen Code verwenden',
			'plex.finishInBrowser' => 'Erlaube Subnext Player auf der geöffneten Plex-Seite und kehre dann zu dieser App zurück.',
			'plex.openAgain' => 'Plex erneut öffnen',
			'plex.browserFailed' => 'Auf diesem Gerät lässt sich die Plex-Anmeldeseite nicht öffnen, daher hier stattdessen ein Code.',
			'plex.waiting' => 'Warte auf Freigabe…',
			'plex.copyCode' => 'Code kopieren',
			'plex.chooseServer' => 'Server auswählen',
			'plex.allConnected' => 'Alle Server dieses Kontos sind bereits verbunden.',
			_ => null,
		} ?? switch (path) {
			'plex.yourServers' => 'Deine Server',
			'plex.sharedWithYou' => 'Mit dir geteilt',
			'plex.connecting' => 'Wird verbunden… das kann ein paar Sekunden dauern',
			'plex.offline' => 'Offline',
			'plex.relayOnly' => 'Nur über Plex Relay, die Wiedergabe kann eingeschränkt sein',
			'plex.codeExpired' => 'Dieser Code ist abgelaufen. Versuch es erneut.',
			'plex.noServers' => 'Dieses Konto hat keine Plex-Server.',
			'plex.errors.noAnswer' => ({required Object server, required Object count}) => '„${server}“ hat unter keiner seiner ${count} angegebenen Adressen geantwortet.',
			'plex.errors.itemGone' => 'Dieser Eintrag ist nicht mehr auf dem Server.',
			'plex.errors.noFile' => 'Keine abspielbare Datei für diesen Eintrag. Quellen, die nur transkodiert abspielbar sind, werden noch nicht unterstützt.',
			'plex.errors.notConnected' => 'Nicht mit einem Plex-Server verbunden.',
			'local.noAccess' => ({required Object where}) => 'Subnext Player kann deine Videos ohne Medienzugriff nicht sehen. Du kannst ihn in ${where} erteilen.',
			'local.settingsIos' => 'der App Einstellungen',
			'local.settingsAndroid' => 'den Android-Einstellungen',
			'local.intro' => 'Spiel Videos ab, die auf diesem Gerät gespeichert sind.\nSubnext Player fragt nur nach Zugriff auf Videos, nie auf alle Dateien.',
			'local.allowAccess' => 'Zugriff auf Videos erlauben',
			'local.pickFolderInstead' => 'Oder stattdessen einen Ordner wählen',
			'local.addShare' => 'Netzwerkfreigabe hinzufügen',
			'local.shares' => 'Netzwerkfreigaben',
			'local.pickedFolders' => 'Ausgewählte Ordner',
			'local.onDevice' => 'Auf diesem Gerät',
			'local.noVideos' => 'Keine Videos auf diesem Gerät gefunden.',
			'local.addFolderShort' => 'Ordner hinzufügen',
			'local.addShareShort' => 'Freigabe hinzufügen',
			'local.scanDevice' => 'Dieses Gerät durchsuchen',
			'local.forgetFolder' => 'Diesen Ordner vergessen',
			'local.folder' => 'Ordner',
			'local.safUnreadable' => ({required Object error}) => 'Dieser Ordner ist nicht mehr lesbar. Vielleicht hat Android die Berechtigung entzogen, also entferne ihn und wähle ihn erneut.\n\n${error}',
			'local.safEmpty' => 'Hier sind keine Videos oder Unterordner.',
			'smb.connectFailed' => ({required Object error}) => 'Verbindung fehlgeschlagen: ${error}',
			'smb.title' => 'Netzwerkfreigabe hinzufügen',
			'smb.explain' => 'Ein NAS oder ein freigegebener Ordner auf einem anderen Computer in deinem Netzwerk.',
			'smb.host' => 'Serveradresse',
			'smb.hostHint' => 'z. B. nas',
			'smb.username' => 'Benutzername',
			'smb.password' => 'Passwort',
			'smb.domain' => 'Domäne (optional)',
			'smb.name' => 'Name (optional)',
			'smb.connectAndAdd' => 'Verbinden und hinzufügen',
			'smb.gone' => 'Diese Freigabe ist nicht mehr eingerichtet.',
			'smb.unreachable' => ({required Object error}) => 'Diese Freigabe war nicht erreichbar. Der Server ist vielleicht im Ruhezustand oder nicht im Netzwerk.\n\n${error}',
			'smb.empty' => 'Hier sind keine Videos oder Ordner.',
			'xtream.lineGone' => 'Dieses Abo ist nicht mehr eingerichtet.',
			'xtream.catalogue.live' => 'Live-TV',
			'xtream.catalogue.vod' => 'Filme',
			'xtream.catalogue.series' => 'Serien',
			'xtream.errors.status' => ({required Object code}) => 'Der Server deines Anbieters hat mit ${code} geantwortet. Versuche es später noch einmal.',
			'xtream.errors.timeout' => 'Der Server deines Anbieters hat nicht rechtzeitig geantwortet.',
			'xtream.errors.unreachable' => 'Diese Adresse war nicht erreichbar. Prüfe den Link oder Serveradresse und Port.',
			'xtream.errors.other' => ({required Object type}) => 'Keine Verbindung zum Server deines Anbieters (${type}).',
			'xtream.errors.notXtream' => 'Diese Adresse hat nicht wie ein IPTV-Server geantwortet. Prüfe den Link oder die Serveradresse.',
			'xtream.errors.rejected' => 'Dein Anbieter hat diese Anmeldung nicht akzeptiert.',
			'xtream.errors.wrongLogin' => 'Falscher Benutzername oder falsches Passwort.',
			'xtream.errors.unnamed' => 'Ohne Namen',
			'xtream.errors.episode' => 'Folge',
			'xtream.errors.noPassword' => 'Für dieses Abo ist kein Passwort gespeichert. Entferne es und füge es erneut hinzu.',
			'xtream.everythingElse' => 'Alles andere',
			'xtream.series.title' => 'Serie',
			'xtream.series.noEpisodes' => 'Dein Anbieter hat für diese Serie keine Folgen geliefert.',
			'xtream.series.season' => ({required Object n}) => 'Staffel ${n}',
			'xtream.remove' => 'Entfernen',
			'xtream.add' => 'IPTV-Abo hinzufügen',
			'xtream.addLine.discardTitle' => 'Eingaben verwerfen?',
			'xtream.addLine.discardBody' => 'Was du hier eingegeben hast, wurde nicht gespeichert.',
			'xtream.addLine.discard' => 'Verwerfen',
			'xtream.addLine.keepEditing' => 'Weiter bearbeiten',
			'xtream.addLine.inactive' => ({required Object status}) => 'Laut deinem Anbieter ist dieses Abo "${status}".',
			'xtream.addLine.noContent' => 'Subnext Player stellt keine Inhalte oder Anbieter bereit, hostet sie nicht und unterstützt sie nicht. Du gibst Adresse und Anmeldung an, und die App spielt ab, was diese Adresse liefert.',
			'xtream.addLine.host' => 'Serveradresse',
			'xtream.addLine.name' => 'Name (optional)',
			'xtream.addLine.nameHint' => 'Wie du dieses Abo nennen möchtest',
			'xtream.addLine.checking' => 'Wird geprüft…',
			'xtream.addLine.verify' => 'Verbinden',
			'xtream.addLine.hostHint' => 'example.com:8080',
			'xtream.addLine.how' => 'Wie hat dein Anbieter dir die Anmeldung geschickt?',
			'xtream.addLine.howHint' => 'Schau in die E-Mail oder Nachricht, die du beim Abschluss bekommen hast.',
			'xtream.addLine.modeLink' => 'Ein langer Link',
			'xtream.addLine.modeLinkSub' => 'Oft M3U-Link oder Playlist-URL genannt.',
			'xtream.addLine.modeLogin' => 'Benutzername und Passwort',
			'xtream.addLine.modeLoginSub' => 'Mit einer Serveradresse wie example.com:8080. Manchmal Xtream-Codes-Anmeldung genannt.',
			'xtream.addLine.modeDevice' => 'Es ist schon auf einem anderen Gerät',
			'xtream.addLine.modeDeviceSub' => 'Schick es vom Handy, statt es hier einzutippen.',
			'xtream.addLine.link' => 'Link von deinem Anbieter',
			'xtream.addLine.paste' => 'Einfügen',
			'xtream.addLine.found' => 'Anmeldung in diesem Link gefunden',
			'xtream.addLine.notALink' => 'Das sieht nicht nach einem Link mit Anmeldung aus. Prüfe ihn oder gib die Daten selbst ein.',
			'xtream.addLine.server' => 'Server',
			'xtream.addLine.show' => 'Anzeigen',
			'xtream.addLine.hide' => 'Verbergen',
			'xtream.addLine.defaultName' => 'TV-Abo',
			'xtream.picker.patternNone' => 'Dieses Muster hat nichts gefunden.',
			'xtream.picker.title' => ({required Object catalogue}) => 'Kategorien: ${catalogue}',
			'xtream.picker.done' => 'Fertig',
			'xtream.picker.noMatch' => ({required Object query}) => 'Nichts passt zu „${query}“.',
			'xtream.picker.noneChosen' => 'Noch nichts ausgewählt.',
			'xtream.picker.search' => 'Alle Kategorien durchsuchen',
			'xtream.picker.searchChannels' => 'Sendernamen suchen',
			'xtream.picker.chosen' => ({required Object n}) => 'Ausgewählt ${n}',
			'xtream.picker.hideWords' => 'Wörter ausblenden',
			'xtream.picker.hideCount' => ({required Object n}) => 'Ausgeblendet ${n}',
			'xtream.picker.pattern' => 'Muster',
			'xtream.picker.untickedOne' => ({required Object name, required Object word}) => '„${name}“ abgewählt, weil „${word}“ es ausblendet.',
			'xtream.picker.untickedMany' => ({required Object n, required Object word}) => '${n} gewählte Kategorien abgewählt, die „${word}“ ausblendet.',
			'xtream.picker.showingHidden' => 'Angezeigt werden die Kategorien, die deine ausgeblendeten Wörter auslassen.',
			'xtream.picker.hiddenCount' => ({required Object n}) => '${n} durch deine Wörter ausgeblendet.',
			'xtream.picker.hideAgain' => 'Wieder ausblenden',
			'xtream.picker.showThem' => 'Anzeigen',
			'xtream.picker.patternHint' => 'Alle Kategorien auswählen oder abwählen, die zu einem Wort oder Muster passen',
			'xtream.picker.selectMatching' => 'Treffer auswählen',
			'xtream.picker.deselectMatching' => 'Treffer abwählen',
			'xtream.picker.groups' => 'Gruppen',
			'xtream.picker.clearAll' => 'Alle abwählen',
			'xtream.picker.selectAll' => 'Alle auswählen',
			'xtream.picker.channelsPicked' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Sender', other: '${n} Sender', ), 
			'xtream.picker.pickedChosen' => ({required Object n}) => '${n} ausgewählt',
			'xtream.picker.categories' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Kategorie', other: '${n} Kategorien', ), 
			'xtream.picker.channels' => 'Sender',
			'xtream.picker.scopeCategories' => 'Kategorien',
			'xtream.picker.scopeChannels' => 'Sender',
			'xtream.picker.fetchingChannels' => 'Alle Sender deines Abos werden geladen, damit sie durchsucht werden können. Das passiert einmal, solange dieser Bildschirm offen ist, und bei einem großen Abo sind es mehrere Megabyte.',
			'xtream.channels.done' => 'Fertig',
			'xtream.channels.search' => 'Diese Kategorie durchsuchen',
			'xtream.channels.pickedOf' => ({required Object picked, required Object total}) => '${picked} von ${total}',
			'xtream.channels.whole' => 'Ganze Kategorie',
			'xtream.channels.selectShown' => 'Angezeigte auswählen',
			'xtream.channels.clear' => 'Abwählen',
			'xtream.channels.clearShown' => 'Angezeigte abwählen',
			'xtream.channels.none' => 'Dein Anbieter listet in dieser Kategorie keine Sender.',
			'xtream.channels.allTicked' => ({required Object n}) => 'Alle ${n} Sender gewählt. Sender, die dein Anbieter später hinzufügt, erscheinen von selbst.',
			'xtream.channels.someTicked' => ({required Object picked, required Object total}) => '${picked} von ${total} gewählt. Nur diese bleiben; später hinzugefügte Sender bleiben verborgen, bis du sie wählst.',
			'xtream.groupCheck.open' => 'Diese Sender prüfen',
			'xtream.groupCheck.title' => 'Sender prüfen',
			'xtream.groupCheck.intro' => ({required Object n, required Object m, required Object minutes}) => '${n} Sender in ${m} Kategorien. Jeder läuft einige Sekunden stumm, einer nach dem anderen, über die Verbindung deines Abos. Das kann dauern: etwa ${minutes} Minuten. Du kannst anhalten und später weitermachen; die Ergebnisse bleiben, bis du die App schließt.',
			'xtream.groupCheck.loading' => ({required Object n, required Object total}) => 'Senderlisten werden gelesen, ${n} von ${total}',
			'xtream.groupCheck.loadFailed' => ({required Object n}) => '${n} Kategorien konnten nicht gelesen werden und werden übersprungen.',
			'xtream.groupCheck.retry' => 'Erneut lesen',
			'xtream.groupCheck.start' => 'Prüfung starten',
			'xtream.groupCheck.resume' => ({required Object n}) => 'Fortsetzen, noch ${n}',
			'xtream.groupCheck.allDone' => 'Alle Sender wurden geprüft.',
			'xtream.groupCheck.keep' => 'Nur funktionierende Sender behalten',
			'xtream.groupCheck.row' => ({required Object ok, required Object bad, required Object left}) => '${ok} funktionieren, ${bad} nicht, ${left} offen',
			'xtream.groupCheck.confirmTitle' => 'Nur funktionierende Sender behalten?',
			'xtream.groupCheck.confirmBody' => ({required Object kept, required Object removed, required Object dropped}) => 'Behält ${kept} funktionierende Sender und entfernt ${removed}. ${dropped} Kategorien ohne funktionierende Sender werden entfernt. Nicht vollständig geprüfte Kategorien bleiben, wie sie sind. Eine eingeschränkte Kategorie ist eine feste Liste: Sender, die dein Anbieter später hinzufügt, bleiben verborgen, bis du sie ankreuzt.',
			'xtream.groupCheck.confirm' => 'Funktionierende behalten',
			'xtream.groupCheck.cancel' => 'Abbrechen',
			'xtream.groupCheck.applied' => ({required Object n}) => 'Funktionierende Sender behalten. ${n} Kategorien ohne welche wurden entfernt.',
			'xtream.groupCheck.nothing' => 'Nichts zu prüfen: Wähle zuerst Kategorien aus.',
			'xtream.check.start' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Sender prüfen', other: '${n} Sender prüfen', ), 
			'xtream.check.stop' => 'Prüfung beenden',
			'xtream.check.progress' => ({required Object n, required Object total}) => 'Prüfe ${n} von ${total}',
			'xtream.check.note' => 'Jeder Sender läuft ein paar Sekunden stumm, einer nach dem anderen, über die Verbindung deines Abos.',
			'xtream.check.keepWorking' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: 'Den ${n} behalten, der geht', other: 'Die ${n} behalten, die gehen', ), 
			'xtream.check.works' => ({required Object seconds}) => 'Geht · ${seconds} s',
			'xtream.check.noPicture' => 'Kein Bild',
			'xtream.check.failed' => 'Fehler',
			'xtream.check.ended' => 'Abgebrochen',
			'xtream.check.showAll' => 'Alle',
			'xtream.check.showWorking' => 'Gehen',
			'xtream.check.showFailed' => 'Gehen nicht',
			'xtream.check.play' => ({required Object name}) => '${name} abspielen',
			'xtream.hidden.title' => 'Wörter ausblenden',
			'xtream.hidden.explain' => 'Eine Kategorie oder ein Sender, der eines dieser Wörter als ganzes Wort enthält, wird aus den Listen ausgelassen. „UK“ blendet „UK News“ aus, aber nicht „Ukraine“. Füge eine Wortgruppe wie „south indian“ hinzu, um sie als Ganzes auszublenden. Groß- und Kleinschreibung spielt keine Rolle.',
			'xtream.hidden.hint' => 'Ein Land, eine Sprache, ein Wort',
			'xtream.hidden.add' => 'Hinzufügen',
			'xtream.hidden.none' => 'Noch nichts ausgeblendet.',
			'xtream.hidden.tapToRemove' => 'Wähle ein Wort aus, um es nicht mehr auszublenden.',
			'xtream.setup.step' => ({required Object n}) => 'Schritt ${n} von 3',
			'xtream.connected.title' => 'Du bist verbunden',
			'xtream.connected.status' => 'Status',
			'xtream.connected.active' => 'Aktiv',
			'xtream.connected.trial' => 'Aktiv, Testzugang',
			'xtream.connected.ends' => 'Endet',
			'xtream.connected.noEnd' => 'Kein Enddatum angegeben',
			'xtream.connected.screens' => 'Bildschirme gleichzeitig',
			'xtream.connected.oneScreen' => 'Dein Abo spielt auf einem Bildschirm gleichzeitig. Läuft es gerade woanders, startet es hier erst, wenn das aufhört.',
			'xtream.connected.liveCategories' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Senderkategorie', other: '${n} Senderkategorien', ), 
			'xtream.connected.available' => 'Sender',
			'xtream.connected.next' => 'Das ist mehr, als jemand schaut. Als Nächstes wählst du die Länder und Arten von Sendern, die du möchtest. Nur diese werden geladen.',
			'xtream.connected.choose' => 'Auswählen, was du schaust',
			'xtream.regions.uk' => 'Vereinigtes Königreich',
			'xtream.regions.us' => 'USA',
			'xtream.regions.ca' => 'Kanada',
			'xtream.regions.au' => 'Australien',
			'xtream.regions.en' => 'Englisch',
			'xtream.regions.de' => 'Deutschland',
			'xtream.regions.at' => 'Österreich',
			'xtream.regions.ch' => 'Schweiz',
			'xtream.regions.fr' => 'Frankreich',
			'xtream.regions.be' => 'Belgien',
			'xtream.regions.nl' => 'Niederlande',
			'xtream.regions.es' => 'Spanien',
			'xtream.regions.latam' => 'Lateinamerika',
			'xtream.regions.pt' => 'Portugal',
			'xtream.regions.br' => 'Brasilien',
			'xtream.regions.it' => 'Italien',
			'xtream.regions.pl' => 'Polen',
			'xtream.regions.tr' => 'Türkei',
			'xtream.regions.gr' => 'Griechenland',
			'xtream.regions.ro' => 'Rumänien',
			'xtream.regions.ru' => 'Russland',
			'xtream.regions.ar' => 'Arabisch',
			'xtream.regions.in' => 'Indien',
			'xtream.regions.pk' => 'Pakistan',
			'xtream.regions.af' => 'Afrika',
			'xtream.regions.jp' => 'Japan',
			'xtream.regions.kr' => 'Korea',
			'xtream.regions.cn' => 'China',
			'xtream.kinds.news' => 'Nachrichten',
			'xtream.kinds.sport' => 'Sport',
			'xtream.kinds.kids' => 'Kinder',
			'xtream.kinds.films' => 'Filme',
			'xtream.kinds.docs' => 'Dokumentation',
			'xtream.kinds.music' => 'Musik',
			'xtream.kinds.entertainment' => 'Unterhaltung',
			'xtream.watch.title' => 'Was schaust du?',
			'xtream.watch.sub' => 'Wähle die Länder, die du willst. Alles andere bleibt draußen, und du kannst es jederzeit ändern.',
			'xtream.watch.languages' => 'Deine Sprachen',
			'xtream.watch.languagesHint' => 'Kategorien, die eine andere Sprache nennen, werden weggelassen. Solche ohne Angabe bleiben.',
			'xtream.watch.languagesHintNone' => 'Wähle die Sprachen, in denen du schaust, und Kategorien in anderen Sprachen werden weggelassen. Gilt für Live-TV, Filme und Serien.',
			'xtream.watch.regions' => 'Länder und Sprachen',
			'xtream.watch.kinds' => 'Arten von Sendern',
			'xtream.watch.more' => ({required Object n}) => 'Alle ${n} anzeigen',
			'xtream.watch.fewer' => 'Weniger anzeigen',
			'xtream.watch.count' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Kategorie ausgewählt', other: '${n} Kategorien ausgewählt', ), 
			'xtream.watch.none' => 'Wähle ein Land, eine Sprache oder eine Art von Sender.',
			'xtream.watch.unplaced' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: 'Sortiert nach den Namen deines Anbieters. ${n} Kategorie passt zu keiner davon: du findest sie unter Feinabstimmung.', other: 'Sortiert nach den Namen deines Anbieters. ${n} Kategorien passen zu keiner davon: du findest sie unter Feinabstimmung.', ), 
			'xtream.watch.fineTune' => 'Feinabstimmung',
			'xtream.watch.chips' => 'Zurück zur Auswahl',
			'xtream.watch.replaceTitle' => 'Deine eigene Auswahl ersetzen?',
			'xtream.watch.replaceBody' => 'Du hast die Auswahl in der Feinabstimmung von Hand geändert. Das ersetzt sie durch das, was diese Auswahl erfasst.',
			'xtream.watch.replace' => 'Ersetzen',
			'xtream.watch.keep' => 'Meine behalten',
			'xtream.watch.next' => 'Weiter',
			'xtream.watch.otherLanguage' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Kategorie in einer anderen Sprache wird weggelassen: Du findest sie unter Feinabstimmung, oder füge oben ihre Sprache hinzu.', other: '${n} Kategorien in anderen Sprachen werden weggelassen: Du findest sie unter Feinabstimmung, oder füge oben ihre Sprache hinzu.', ), 
			'xtream.review.title' => 'Das wirst du sehen',
			'xtream.review.live' => 'Live-TV',
			'xtream.review.movies' => 'Filme',
			'xtream.review.series' => 'Serien',
			'xtream.review.chosen' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Kategorie', other: '${n} Kategorien', ), 
			'xtream.review.notAdded' => 'Noch nicht hinzugefügt',
			'xtream.review.add' => 'Hinzufügen',
			'xtream.review.change' => 'Ändern',
			'xtream.review.neverShow' => 'Nie anzeigen',
			'xtream.review.neverShowSub' => 'Alles mit diesen Wörtern ausblenden',
			'xtream.review.neverShowNone' => 'Nichts ausgeblendet',
			'xtream.review.edit' => 'Bearbeiten',
			'xtream.review.later' => 'Du kannst das alles später unter Einstellungen, Erweiterte Quellen ändern.',
			'xtream.review.open' => 'Live-TV öffnen',
			'transfer.noNetwork' => 'Dieses Gerät ist in keinem WLAN- oder Ethernet-Netzwerk. Verbinde es mit demselben Netzwerk wie das andere Gerät und versuch es erneut.',
			'transfer.cannotListen' => ({required Object error}) => 'Empfang konnte nicht gestartet werden: ${error}',
			'transfer.expired' => 'Dieser Code ist abgelaufen. Starte neu, um einen neuen zu bekommen.',
			'transfer.wentWrong' => ({required Object error}) => 'Etwas ist schiefgelaufen: ${error}',
			'transfer.wentWrongPlain' => 'Etwas ist schiefgelaufen.',
			'transfer.gettingReady' => 'Wird vorbereitet…',
			'transfer.waitingOther' => 'Warte auf das andere Gerät…',
			'transfer.copyCode' => 'Code kopieren',
			'transfer.scanInstead' => 'Stattdessen seinen Code scannen',
			'transfer.typeInstead' => 'Stattdessen seinen Code eingeben',
			'transfer.done' => 'Fertig',
			'transfer.close' => 'Schließen',
			'transfer.receive.cannotSave' => ({required Object error}) => 'Die Einstellungen konnten nicht gespeichert werden: ${error}',
			'transfer.receive.title' => 'Einstellungen empfangen',
			'transfer.receive.asking' => 'Das andere Gerät wird gefragt…',
			'transfer.receive.awaitingPush' => 'Warte, bis das andere Gerät sendet. Stimm dort zu, wenn es fragt.',
			'transfer.receive.saving' => 'Wird gespeichert…',
			'transfer.receive.waitingInstructions' => 'Öffne auf dem Gerät mit deinen Einstellungen Einstellungen, Auf ein anderes Gerät übertragen, und wähle Senden. Scanne dann diesen Code.',
			'transfer.receive.scanInstructions' => 'Öffne auf dem Gerät mit deinen Einstellungen Einstellungen, Auf ein anderes Gerät übertragen, und wähle Senden und dann Code anzeigen. Richte die Kamera darauf.',
			'transfer.receive.showMine' => 'Stattdessen meinen Code anzeigen',
			'transfer.receive.typeInstructions' => 'Öffne auf dem Gerät mit deinen Einstellungen Einstellungen, Auf ein anderes Gerät übertragen, und wähle Senden und dann Code anzeigen. Gib dann ein, was es anzeigt.',
			'transfer.receive.connect' => 'Verbinden',
			'transfer.receive.review' => 'Ein anderes Gerät möchte dir das hier senden. Was hier schon unter demselben Namen existiert, wird ersetzt; sonst wird nichts entfernt.',
			'transfer.receive.saveThese' => 'Speichern',
			'transfer.receive.decline' => 'Ablehnen',
			'transfer.receive.saved' => 'Fertig. Deine Einstellungen sind auf diesem Gerät.',
			'transfer.pairing.noCamera' => 'Keine Kamera? Wähle dort Code eingeben und gib ein:',
			'transfer.pairing.qrLabel' => 'Code zum Scannen vom anderen Gerät',
			'transfer.pairing.cameraOff' => 'Die Kamera ist für diese App ausgeschaltet. Gib stattdessen den Code ein oder erlaube die Kamera in den Einstellungen deines Handys.',
			'transfer.pairing.cameraFailed' => 'Die Kamera konnte nicht starten. Gib stattdessen den Code ein.',
			'transfer.pairing.foreign' => 'Das ist kein Code aus dieser App.',
			'transfer.pairing.checkEntry' => 'Prüfe die Adresse (etwa 192.168.1.20:41234) und den 16-stelligen Code.',
			'transfer.pairing.address' => 'Adresse',
			'transfer.pairing.code' => 'Code',
			'transfer.pane.explain' => 'Kopiere deine Quellen, Schlüssel und Einstellungen auf ein anderes Gerät im selben WLAN, damit du sie nicht noch einmal eintippen musst. Es geht direkt von einem Gerät zum anderen, verschlüsselt mit einem Code, den nur die beiden Bildschirme kennen, und das empfangende Gerät fragt, bevor es etwas speichert.',
			'transfer.pane.notCopied' => 'Nicht kopiert: Plex (verknüpfe es auf dem anderen Gerät mit dessen eigenem Code), Verlauf, Favoriten und die Einwilligung für Erweiterte Quellen und KI-Funktionen, die jedes Gerät selbst einholt.',
			'transfer.pane.receive' => 'Von einem anderen Gerät empfangen',
			'transfer.pane.send' => 'An ein anderes Gerät senden',
			'transfer.notes.aiLocal' => 'Dein KI-Anbieter läuft auf diesem Gerät, deshalb wird er nicht gesendet. Richte ihn dort mit der Adresse dieses Geräts in deinem Netzwerk neu ein.',
			'transfer.notes.xtreamHidden' => 'Die IPTV-Konten sind gespeichert, aber ausgeblendet. Schalte Erweiterte Quellen in den Einstellungen ein, um sie zu nutzen.',
			'transfer.notes.aiAsks' => 'KI-Funktionen fragen, bevor sie etwas an den Anbieter senden.',
			'transfer.notes.partial' => ({required Object failed}) => 'Nicht gespeichert: ${failed}. Der Rest wurde gespeichert.',
			'transfer.send.cannotRead' => ({required Object error}) => 'Die Einstellungen dieses Geräts konnten nicht gelesen werden: ${error}',
			'transfer.send.askTitle' => ({required Object host}) => 'An ${host} senden?',
			'transfer.send.askBody' => ({required Object summary}) => 'Ein Gerät in deinem Netzwerk hat diesen Code gescannt und fragt nach:\n\n${summary}\n\nStimm nur zu, wenn du das gerade auf diesem Gerät angefordert hast.',
			'transfer.send.notNow' => 'Nicht jetzt',
			'transfer.send.send' => 'Senden',
			'transfer.send.title' => 'Einstellungen senden',
			'transfer.send.reading' => 'Deine Einstellungen werden gelesen…',
			'transfer.send.sending' => 'Wird gesendet. Das andere Gerät fragt, bevor es etwas speichert.',
			'transfer.send.explain' => 'Kopiert das hier auf ein anderes Gerät im selben WLAN, damit du es nicht noch einmal eintippen musst. Es geht direkt dorthin und ist verschlüsselt; nichts läuft über uns.',
			'transfer.send.nothing' => 'Auf diesem Gerät ist noch nichts eingerichtet, das gesendet werden könnte.',
			'transfer.send.proceed' => 'Weiter',
			'transfer.send.showInstead' => 'Stattdessen einen Code anzeigen',
			'transfer.send.typeInstead' => 'Stattdessen den Code eingeben',
			'transfer.send.scanInstructions' => 'Öffne auf dem anderen Gerät Einstellungen, Auf ein anderes Gerät übertragen, und wähle Empfangen. Richte die Kamera auf den Code, den es anzeigt.',
			'transfer.send.showInstructions' => 'Öffne auf dem anderen Gerät Einstellungen, Auf ein anderes Gerät übertragen, und wähle Empfangen und dann Seinen Code scannen, und richte seine Kamera hierher. Du wirst gefragt, bevor etwas gesendet wird.',
			'transfer.send.typeInstructions' => 'Öffne auf dem anderen Gerät Einstellungen, Auf ein anderes Gerät übertragen, und wähle Empfangen. Gib dann ein, was es anzeigt.',
			'transfer.send.sent' => 'Gesendet. Das andere Gerät hat deine Einstellungen gespeichert.',
			'transfer.item.preferences' => 'Einstellungen',
			'transfer.item.preferencesSub' => 'Wiedergabe- und Untertitelwahl, ausgeblendete Wörter und Platzierung in der Mediathek.',
			'transfer.item.xtream' => 'IPTV-Konten',
			'transfer.item.xtreamSub' => 'Anmeldungen und die gewählten Kategorien und Sender.',
			'transfer.item.smb' => 'Netzwerkfreigaben',
			'transfer.item.smbSub' => 'SMB-Freigaben und ihre Passwörter.',
			'transfer.item.tmdb' => 'TMDB-Schlüssel',
			'transfer.item.tmdbSub' => 'Dein eigener Schlüssel für die Filter nach Genre, Bewertung und Sprache.',
			'transfer.item.ai' => 'KI-Anbieter',
			'transfer.item.aiSub' => 'Die KI-Anbieter, die du hinzugefügt hast, mit Modellen und Schlüsseln, in der Reihenfolge, in der sie versucht werden.',
			'transfer.item.settings' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Einstellung', other: '${n} Einstellungen', ), 
			'transfer.item.accounts' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Konto', other: '${n} Konten', ), 
			'transfer.item.shares' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Freigabe', other: '${n} Freigaben', ), 
			'transfer.item.notBundle' => 'Das war kein Einstellungspaket.',
			'transfer.item.newer' => 'Dieses Paket stammt aus einer neueren Version der App. Aktualisiere dieses Gerät und versuch es erneut.',
			'transfer.item.trackers' => 'Wiedergabe-Tracking',
			'transfer.item.trackersSub' => 'Deine Anmeldungen bei Trakt, Simkl, AniList und MyAnimeList. Sie hier anzunehmen heißt zuzustimmen, dass auch auf diesem Gerät Gesehenes gesendet wird.',
			'transfer.item.guides' => 'TV-Guides',
			'transfer.item.guidesSub' => 'Die Guide-Adressen, die du für „Was läuft“ hinzugefügt hast. Eine Adresse kann einen Login enthalten, deshalb geht sie nur an ein Gerät, das du freigibst.',
			'transfer.item.guideCount' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Guide', other: '${n} Guides', ), 
			'transfer.item.services' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '${n} Dienst', other: '${n} Dienste', ), 
			'transfer.client.declined' => 'Das andere Gerät hat die Einstellungen nicht angenommen.',
			'transfer.client.wrongCode' => 'Der Code war nicht richtig. Vergleich ihn mit dem anderen Bildschirm.',
			'transfer.client.used' => 'Das andere Gerät hat schon etwas empfangen. Öffne dort Empfangen erneut, um einen neuen Code zu bekommen.',
			'transfer.client.tooBig' => 'Das war zu viel zum Senden.',
			'transfer.client.unreadable' => 'Das andere Gerät konnte das nicht lesen.',
			'transfer.client.unexpected' => ({required Object status}) => 'Das andere Gerät hat unerwartet geantwortet (${status}).',
			'transfer.client.refusedToSend' => 'Das andere Gerät hat dem Senden seiner Einstellungen nicht zugestimmt.',
			'transfer.client.busy' => 'Das andere Gerät antwortet bereits jemand anderem. Bitte es um einen neuen Code.',
			'transfer.client.unreachable' => ({required Object address}) => '${address} war nicht erreichbar. Beide Geräte müssen im selben WLAN sein, und das andere muss seinen Code noch anzeigen.',
			'transfer.client.dropped' => 'Die Verbindung ist zwischendurch abgebrochen.',
			'transfer.client.noAnswer' => ({required Object address}) => 'Keine Antwort von ${address}. Prüfe den anderen Bildschirm.',
			'mediaBrowser.errors.signedOut' => ({required Object server}) => '${server} akzeptiert diese Anmeldung nicht mehr. Entferne ihn unter Einstellungen, Quellen und füge ihn erneut hinzu.',
			'mediaBrowser.errors.status' => ({required Object server, required Object code}) => '${server} hat mit ${code} geantwortet.',
			'mediaBrowser.errors.unreachable' => ({required Object server}) => '${server} war nicht erreichbar. Er ist vielleicht im Ruhezustand oder nicht im Netzwerk.',
			'mediaBrowser.errors.notAServer' => 'Unter dieser Adresse hat kein Jellyfin- oder Emby-Server geantwortet. Prüfe sie, auch den Port (meist 8096).',
			'mediaBrowser.errors.badAnswer' => 'Der Server hat auf eine Weise geantwortet, die diese App nicht versteht.',
			'mediaBrowser.errors.wrongLogin' => 'Falscher Benutzername oder falsches Passwort.',
			'mediaBrowser.title' => 'Mit Jellyfin oder Emby verbinden',
			'mediaBrowser.explain' => 'Subnext Player spielt ab, was dein eigener Server bereits hat. Deine Anmeldung bleibt auf diesem Gerät und erreicht niemanden außer deinem Server.',
			'mediaBrowser.address' => 'Serveradresse',
			'mediaBrowser.addressHint' => 'z. B. 192.168.1.20:8096',
			'mediaBrowser.find' => 'Server suchen',
			'mediaBrowser.finding' => 'Server wird gesucht…',
			'mediaBrowser.found' => ({required Object name, required Object kind, required Object version}) => '${name} · ${kind} ${version}',
			'mediaBrowser.username' => 'Benutzername',
			'mediaBrowser.password' => 'Passwort',
			'mediaBrowser.signIn' => 'Anmelden',
			'mediaBrowser.signingIn' => 'Wird angemeldet…',
			'mediaBrowser.useQuickConnect' => 'Stattdessen Quick Connect verwenden',
			'mediaBrowser.usePassword' => 'Stattdessen Benutzername und Passwort verwenden',
			'mediaBrowser.quickConnectExplain' => 'Öffne auf einem Handy oder Computer, der schon bei Jellyfin angemeldet ist, dein Profil, Quick Connect, und gib ein:',
			'mediaBrowser.waiting' => 'Warte auf Freigabe…',
			'mediaBrowser.otherAddress' => 'Andere Adresse verwenden',
			'mediaBrowser.connected' => ({required Object name}) => 'Mit ${name} verbunden.',
			'trackers.errors.unavailable' => ({required Object service}) => '${service} war nicht erreichbar. Es wird erneut versucht.',
			'trackers.errors.denied' => 'Die Anmeldung wurde abgelehnt.',
			'trackers.errors.expired' => 'Dieser Code ist abgelaufen. Starte neu, um einen neuen zu bekommen.',
			'trackers.errors.badPaste' => 'Das ist nicht, was die Anmeldeseite angezeigt hat. Kopiere es erneut und füge alles ein.',
			'trackers.malCaught' => 'Angemeldet. Du kannst dieses Fenster schließen und zu Subnext Player zurückkehren.',
			'trackers.intro' => 'Sende, was du auf deinen eigenen Servern zu Ende schaust, an einen Verlaufsdienst. Nichts aus IPTV wird gesendet, und nichts geht an uns.',
			'trackers.animeNote' => 'AniList und MyAnimeList bekommen nur Titel, die dein Server als Anime kennzeichnet, gesucht nach Namen.',
			'trackers.signedInAs' => ({required Object name}) => 'Angemeldet als ${name}',
			'trackers.signedIn' => 'Angemeldet',
			'trackers.notConnected' => 'Nicht verbunden',
			'trackers.signIn' => 'Anmelden',
			'trackers.signOut' => 'Abmelden',
			'trackers.pending' => ({required num n}) => (_root.$meta.cardinalResolver ?? PluralResolvers.cardinal('de'))(n, one: '1 Wiedergabe wartet darauf, gesendet zu werden.', other: '${n} Wiedergaben warten darauf, gesendet zu werden.', ), 
			'trackers.consentTitle' => ({required Object service}) => 'Deine Wiedergaben an ${service} senden?',
			'trackers.consentBody' => ({required Object service}) => 'Wenn du einen Film oder eine Folge von deinem eigenen Plex-, Jellyfin- oder Emby-Server zu Ende schaust, sendet Subnext Player an ${service} den Titel, das Jahr, die IMDb-, TMDB- oder TVDB-ID und wann du es gesehen hast. Es geht direkt von diesem Gerät an ${service}, nie über uns. Nichts aus IPTV wird gesendet. Du kannst dich jederzeit unter Einstellungen, Wiedergabe-Tracking abmelden.',
			'trackers.consentAnime' => ({required Object service}) => 'An ${service} gehen nur Titel, die dein Server als Anime kennzeichnet, und sie werden über eine Suche nach ihrem Namen bei ${service} gefunden.',
			'trackers.agree' => 'Weiter',
			'trackers.notNow' => 'Nicht jetzt',
			'trackers.signInTitle' => ({required Object service}) => 'Bei ${service} anmelden',
			'trackers.deviceCodeExplain' => ({required Object url}) => 'Öffne auf einem beliebigen Gerät ${url} und gib ein:',
			'trackers.waiting' => 'Warte auf Freigabe…',
			'trackers.browserExplain' => ({required Object service}) => 'Öffne diese Adresse in einem Browser, melde dich bei ${service} an und erlaube Subnext Player. Füge dann unten ein, was ${service} dir gibt.',
			'trackers.anilistPaste' => 'AniList zeigt nach der Freigabe ein langes Token an. Kopiere es vollständig.',
			'trackers.malPaste' => 'Auf diesem Gerät schließt die App die Anmeldung selbst ab. War der Browser woanders, endet er auf einer Seite, die nicht lädt: Kopiere deren vollständige Adresse.',
			'trackers.tvHint' => 'Auf einem Fernseher melde dich auf dem Handy an und übertrage es mit Auf ein anderes Gerät übertragen hierher.',
			'trackers.pasteLabel' => 'Hier einfügen',
			'trackers.finish' => 'Anmeldung abschließen',
			'trackers.copyAddress' => 'Adresse kopieren',
			'trackers.connected' => ({required Object service}) => 'Mit ${service} verbunden.',
			'seerr.errors.notASeerr' => 'Unter dieser Adresse hat kein Overseerr-, Jellyseerr- oder Seerr-Server geantwortet. Prüfe sie, auch den Port (meist 5055).',
			'seerr.errors.behindAccess' => 'Diese Adresse liegt hinter Cloudflare Access, das die App auf eine Anmeldeseite schickt, die sie nicht nutzen kann. Der Betreiber kann eine Access-Regel hinzufügen, die /api/* umgeht, denn Seerr meldet Nutzer selbst an.',
			'seerr.errors.badKey' => 'Der Server hat diesen API-Schlüssel nicht angenommen.',
			'seerr.errors.refused' => 'Der Server hat diese Anmeldung nicht angenommen.',
			'seerr.errors.status' => ({required Object code}) => 'Der Server hat mit ${code} geantwortet.',
			'seerr.errors.unreachable' => 'Der Anfrage-Server war nicht erreichbar.',
			'seerr.errors.signedOut' => 'Der Anfrage-Server akzeptiert diese Anmeldung nicht mehr. Verbinde ihn erneut unter Einstellungen, Anfragen.',
			'seerr.errors.alreadyRequested' => 'Das wurde bereits angefragt.',
			'seerr.intro' => 'Verbinde deinen eigenen Overseerr-, Jellyseerr- oder Seerr-Server, um Filme und Serien anzufragen, die deine Mediathek noch nicht hat. Anfragen gehen an deinen Server und nirgendwo sonst; wer ihn betreibt, entscheidet über den Rest.',
			'seerr.address' => 'Serveradresse',
			'seerr.addressHint' => 'z. B. 192.168.1.20:5055',
			'seerr.find' => 'Server suchen',
			'seerr.withPlex' => 'Mit meinem Plex-Konto anmelden',
			'seerr.withPassword' => 'Mit Benutzername und Passwort anmelden',
			'seerr.withKey' => 'API-Schlüssel verwenden',
			'seerr.username' => 'Benutzername oder E-Mail',
			'seerr.password' => 'Passwort',
			'seerr.apiKey' => 'API-Schlüssel',
			'seerr.keyNote' => 'Ein API-Schlüssel handelt als Administrator des Servers, Anfragen damit laufen also nicht unter deinem Namen. Melde dich lieber an.',
			'seerr.connect' => 'Verbinden',
			'seerr.connecting' => 'Wird verbunden…',
			'seerr.connected' => ({required Object title, required Object name}) => 'Mit ${title} verbunden als ${name}',
			'seerr.disconnect' => 'Trennen',
			'seerr.myRequests' => 'Deine letzten Anfragen',
			'seerr.none' => 'Noch keine Anfragen.',
			'seerr.statusPending' => 'Wartet auf Freigabe',
			'seerr.statusApproved' => 'Freigegeben',
			'seerr.statusDeclined' => 'Abgelehnt',
			'seerr.statusAvailable' => 'Verfügbar',
			'seerr.rowTitle' => ({required Object title}) => 'Bei ${title} anfragen',
			'seerr.requested' => 'Angefragt',
			'seerr.partial' => 'Teilweise verfügbar',
			'seerr.askTitle' => ({required Object title}) => '${title} anfragen?',
			'seerr.askMovie' => ({required Object server}) => 'Damit bittest du ${server}, den Film hinzuzufügen. Wer ihn betreibt, entscheidet darüber.',
			'seerr.askShow' => ({required Object server}) => 'Damit bittest du ${server}, alle Staffeln hinzuzufügen. Wer ihn betreibt, entscheidet darüber.',
			'seerr.request' => 'Anfragen',
			'seerr.sent' => ({required Object title}) => '${title} angefragt.',
			'film.play' => 'Abspielen',
			'film.resume' => ({required Object time}) => 'Fortsetzen ab ${time}',
			'film.fromStart' => 'Von vorn abspielen',
			'film.gone' => 'Dieser Film ist nicht mehr auf dem Server, oder der Server ist nicht erreichbar.',
			'film.trailer' => 'Trailer',
			'film.trailerNoApp' => 'Auf diesem Gerät kann nichts den Trailer öffnen.',
			'film.rtAudience' => ({required Object pct}) => 'RT Publikum ${pct}%',
			'errors.addressHidden' => '(Adresse verborgen)',
			_ => null,
		};
	}
}
