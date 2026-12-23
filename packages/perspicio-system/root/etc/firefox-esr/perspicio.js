// Padrões de privacidade do Perspicio OS para o Firefox ESR.
//
// São valores iniciais, e não políticas: a pessoa pode mudar tudo nas configurações do Firefox, e
// ele não mostra o aviso "gerenciado pela sua organização". Ficaram de fora ajustes que quebram
// sites, como resistFingerprinting, bloqueio de WebGL ou de DRM e limpeza de cookies ao sair.

// Nenhum dado de uso, estudo ou relatório de falha é enviado
pref("datareporting.healthreport.uploadEnabled", false);
pref("datareporting.policy.dataSubmissionEnabled", false);
pref("datareporting.usage.uploadEnabled", false);
pref("toolkit.telemetry.unified", false);
pref("toolkit.telemetry.archive.enabled", false);
pref("toolkit.telemetry.newProfilePing.enabled", false);
pref("toolkit.telemetry.shutdownPingSender.enabled", false);
pref("toolkit.telemetry.updatePing.enabled", false);
pref("toolkit.telemetry.bhrPing.enabled", false);
pref("toolkit.telemetry.firstShutdownPing.enabled", false);
pref("toolkit.coverage.opt-out", true);
pref("app.normandy.enabled", false);
pref("app.shield.optoutstudies.enabled", false);
pref("browser.discovery.enabled", false);
pref("browser.crashReports.unsubmittedCheck.autoSubmit2", false);
pref("dom.private-attribution.submission.enabled", false);

// Sem publicidade nem conteúdo patrocinado
pref("browser.newtabpage.activity-stream.showSponsored", false);
pref("browser.newtabpage.activity-stream.showSponsoredTopSites", false);
pref("browser.newtabpage.activity-stream.feeds.section.topstories", false);
pref("browser.newtabpage.activity-stream.feeds.telemetry", false);
pref("browser.newtabpage.activity-stream.telemetry", false);
pref("browser.newtabpage.activity-stream.default.sites", "");
pref("browser.newtabpage.activity-stream.asrouter.userprefs.cfr.addons", false);
pref("browser.newtabpage.activity-stream.asrouter.userprefs.cfr.features", false);
pref("browser.urlbar.suggest.quicksuggest.sponsored", false);
pref("browser.urlbar.quicksuggest.dataCollection.enabled", false);
pref("browser.urlbar.trending.featureGate", false);

// Pede aos sites que não vendam nem compartilhem os dados. A proteção contra rastreamento
// continua no nível "Padrão" do Firefox, o mais compatível.
pref("privacy.globalprivacycontrol.enabled", true);

// Integração com o sistema: idioma do computador e janelas de arquivo do Plasma
pref("intl.locale.requested", "");
pref("widget.use-xdg-desktop-portal.file-picker", 1);
pref("browser.aboutwelcome.enabled", false);
pref("browser.startup.homepage_override.mstone", "ignore");
