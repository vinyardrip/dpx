## Completed
- [x] 2026-12-25 13:23: [FEAT] dpx -h: tunnel описан как 'cloudflare or ngrok' — добавить SSH-провайдеров (localhost.run, pinggy) в глобальный help (dpx.sh:90,159) <!-- id: qhcbaua5 -->
- [x] 2026-12-25 13:46: [FEAT] tunnel: ssh-провайдеры localhost.run и pinggy — промпт выбора, --provider, дефолт в конфиге, доки <!-- id: 0vfea7ak -->
- [x] 2026-12-26 11:21: [FEAT] dpx new: добавить флаг --here (или интерактивный выбор) для инициализации DDEV в текущей директории <!-- id: 1ke93lfm -->
  * Note (2026-11-15 07:11 UTC): Сейчас dpx new всегда жестко создает проект по дефолтному пути ~/projects/work/php/. Это ломает сценарий, когда нужно настроить DDEV для уже существующего проекта (например, boiler-vite-agent с папкой backend). Решение: если передан флаг --here или выбрана опция 'Current directory', использовать pwd вместо дефолтного пути.
  * Note (2026-12-26 11:21 UTC): Added interactive location selector (new_select_location) in commands/new.sh when --here and project name are omitted, synced i18n/README docs, and added tests in tests/test_here.sh
- [x] 2026-12-26 11:21: [BUG] refresh: не подхватывает конкретную БД из wp-config.php <!-- id: ppe0qbmf -->
  * Note (2026-12-26 11:21 UTC): Verified db_get_db_name extraction and refresh.sh prefix-matched dump picking (tested in tests/test_tunnel_patch.sh); keeping DDEV target DB as db per architecture
- [x] 2026-12-26 11:21: [NOT TESTED] CMS Support: Joomla и OpenCart <!-- id: xexioper -->
  * Note (2026-12-26 11:21 UTC): Added ocStore support in configure_cms_for_ddev (lib/cms.sh) and db_post_import_cms (lib/database.sh), and added unit/mocked-command tests for Joomla, OpenCart, and ocStore in tests/test_cms_support.sh
- [x] 2026-12-26 11:21: [DEFERRED] logging: критические ошибки только в консоль <!-- id: u4eou515 -->
  * Note (2026-12-26 11:21 UTC): Added _dpx_log_append in lib/io.sh so print_warning, print_error, and print_fatal duplicate timestamped plain-text entries to DPX_SESSION_LOG_FILE while preserving stderr output; added unit tests in tests/test_core.sh
