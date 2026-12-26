#!/usr/bin/env bash
# =================================================================
# DPX Integration/Unit Tests: CMS Support (Joomla, OpenCart, ocStore)
#
# Covers:
#   - detect_cms_type() & select_cms_type() for Joomla/OpenCart/PHP;
#   - configure_cms_for_ddev() / configure_joomla_config() /
#     configure_opencart_config() (incl. ocStore + admin/config.php);
#   - db_post_import_cms() cache cleanup preserving index.html for
#     Joomla, OpenCart, and ocStore;
#   - cmd_deploy / cmd_refresh / cmd_migrate / cmd_to_prod end-to-end
#     command flows for Joomla, OpenCart, and ocStore with mocked DDEV
#     + PHP serialize-safe helper execution.
# =================================================================

if (( BASH_VERSINFO[0] < 4 )); then
    echo "ERROR: Tests require Bash 4.0+" >&2
    exit 1
fi

TESTS_DIR="$(cd "$(dirname "$0")" && pwd)"
DPX_ROOT="$(cd "$TESTS_DIR/.." && pwd)"
export DPX_ROOT

# shellcheck disable=SC1091
source "$TESTS_DIR/test_framework.sh"

print_test_header "Unit & Command Tests: CMS Support (Joomla / OpenCart / ocStore)" "1.0.0"
setup_temp_dir >/dev/null

export DPX_LANG=en
export NO_COLOR=1

source "$DPX_ROOT/lib/core.sh"
# shellcheck disable=SC2034
DEFAULT_CONFIG["ddev_projects_base_path"]="$TEST_TEMP_DIR/ws"
# shellcheck disable=SC2034
DEFAULT_CONFIG["db_local_path"]="$TEST_TEMP_DIR/db_local"
# shellcheck disable=SC2034
DEFAULT_CONFIG["db_prod_path"]="$TEST_TEMP_DIR/db_prod"
# shellcheck disable=SC2034
DEFAULT_CONFIG["devilbox_path_root"]="$TEST_TEMP_DIR/devilbox"
# shellcheck disable=SC2034
DEFAULT_CONFIG["devilbox_data_base_path"]="$TEST_TEMP_DIR/devilbox/data"
# shellcheck disable=SC2034
DEFAULT_CONFIG["project_tld"]="lo"
# shellcheck disable=SC2034
DEFAULT_CONFIG["default_prod_tld"]="by"

mkdir -p "$TEST_TEMP_DIR/ws" "$TEST_TEMP_DIR/db_local" "$TEST_TEMP_DIR/db_prod" "$TEST_TEMP_DIR/devilbox/data"

source "$DPX_ROOT/lib/cms.sh"
source "$DPX_ROOT/lib/args.sh"
source "$DPX_ROOT/lib/ddev.sh"
source "$DPX_ROOT/lib/database.sh"
source "$DPX_ROOT/lib/projects.sh"
source "$DPX_ROOT/lib/devilbox.sh"

# shellcheck disable=SC1091
source "$DPX_ROOT/commands/deploy.sh"
# shellcheck disable=SC1091
source "$DPX_ROOT/commands/refresh.sh"
# shellcheck disable=SC1091
source "$DPX_ROOT/commands/migrate.sh"
# shellcheck disable=SC1091
source "$DPX_ROOT/commands/to-prod.sh"

check_value() {
    if [[ "$1" == "$2" ]]; then
        test_pass
    else
        test_fail "expected '$1', got '$2'"
    fi
}

# =================================================================
# MOCK DDEV + DOCKER COMPOSE
# =================================================================

CMS_MOCK_BIN="$TEST_TEMP_DIR/mockbin"
CMS_MOCK_LOG="$TEST_TEMP_DIR/mock_ddev.log"
mkdir -p "$CMS_MOCK_BIN"

cat > "$CMS_MOCK_BIN/ddev" << 'EOF'
#!/usr/bin/env bash
printf '%s\n' "ARGS:$*" >> "${DPX_CMS_MOCK_LOG}"
printf '%s\n' "CWD:$PWD" >> "${DPX_CMS_MOCK_LOG}"

case "${1:-}" in
    --version)
        echo "ddev version v1.25.5"
        exit 0
        ;;
    describe)
        if [[ -f "$PWD/.ddev/config.yaml" ]]; then
            exit 0
        fi
        # Check project name argument in isolated workspace
        if [[ -n "${2:-}" && -f "${DPX_MOCK_WS:-}/$2/.ddev/config.yaml" ]]; then
            exit 0
        fi
        exit 1
        ;;
    list)
        if [[ -n "${DPX_MOCK_RUNNING:-}" ]]; then
            echo "$DPX_MOCK_RUNNING"
        fi
        exit 0
        ;;
    config)
        mkdir -p "$PWD/.ddev"
        local_name="testproj"
        for a in "$@"; do
            if [[ "$prev" == "--project-name" ]]; then
                local_name="$a"
            fi
            prev="$a"
        done
        cat > "$PWD/.ddev/config.yaml" << YAML
name: $local_name
type: php
php_version: "8.1"
YAML
        exit 0
        ;;
    import-db)
        src=""
        for a in "$@"; do
            case "$a" in
                --src=*)  src="${a#--src=}" ;;
                --file=*) src="${a#--file=}" ;;
            esac
        done
        if [[ -n "$src" && -f "$src" ]]; then
            cp "$src" "$PWD/.dpx_last_imported.sql"
        fi
        exit 0
        ;;
    export-db)
        out=""
        for a in "$@"; do
            case "$a" in
                --file=*) out="${a#--file=}" ;;
            esac
        done
        if [[ -n "$out" ]]; then
            printf '%s\n' "-- Exported mock DB" > "$out"
        fi
        exit 0
        ;;
    exec)
        shift
        if [[ "${1:-}" == "php" ]]; then
            shift
            php_bin=""
            if php -v >/dev/null 2>&1; then
                php_bin="php"
            else
                for cand in "$HOME"/.local/share/mise/installs/php/*/bin/php; do
                    if [[ -x "$cand" ]]; then
                        php_bin="$cand"
                        break
                    fi
                done
            fi
            if [[ -n "$php_bin" ]]; then
                "$php_bin" "$@"
                exit $?
            fi
            # Fallback if host php is absent: copy --in= to --out= with sed URL swap
            in_f="" out_f="" old_u="" new_u=""
            for a in "$@"; do
                case "$a" in
                    --in=*)  in_f="${a#--in=}" ;;
                    --out=*) out_f="${a#--out=}" ;;
                    --old=*) old_u="${a#--old=}" ;;
                    --new=*) new_u="${a#--new=}" ;;
                esac
            done
            if [[ -n "$in_f" && -n "$out_f" && -f "$in_f" ]]; then
                sed "s|${old_u}|${new_u}|g" "$in_f" > "$out_f"
            fi
            exit 0
        fi
        exit 0
        ;;
    snapshot)
        echo "mock_snapshot_ok"
        exit 0
        ;;
    *)
        exit 0
        ;;
esac
EOF
chmod +x "$CMS_MOCK_BIN/ddev"

cat > "$CMS_MOCK_BIN/docker" << 'EOF'
#!/usr/bin/env bash
exit 1
EOF
chmod +x "$CMS_MOCK_BIN/docker"

cat > "$CMS_MOCK_BIN/sleep" << 'EOF'
#!/usr/bin/env bash
exit 0
EOF
chmod +x "$CMS_MOCK_BIN/sleep"

export DPX_CMS_MOCK_LOG="$CMS_MOCK_LOG"
export DPX_MOCK_WS="$TEST_TEMP_DIR/ws"

# =================================================================
# SECTION A: detect_cms_type & select_cms_type
# =================================================================

echo ""
echo "${TEST_CYAN}=== CMS Detection & Interactive Selector ===${TEST_RESET}"

joomla_dir="$TEST_TEMP_DIR/detect_joomla"
create_fake_joomla_project "$joomla_dir" "joomdet" >/dev/null

test_start "detect_cms_type identifies Joomla by configuration.php + JConfig"
check_value "joomla" "$(detect_cms_type "$joomla_dir")"

non_joomla_dir="$TEST_TEMP_DIR/detect_non_joomla"
mkdir -p "$non_joomla_dir"
printf '<?php // not joomla\n' > "$non_joomla_dir/configuration.php"

test_start "detect_cms_type ignores non-Joomla configuration.php"
check_value "php" "$(detect_cms_type "$non_joomla_dir")"

opencart_dir="$TEST_TEMP_DIR/detect_opencart"
mkdir -p "$opencart_dir/system"
cat > "$opencart_dir/config.php" << 'PHPEOF'
<?php
define('DB_HOSTNAME', 'localhost');
define('DB_DATABASE', 'oc_prod');
PHPEOF
echo '<?php // system config' > "$opencart_dir/system/config.php"

test_start "detect_cms_type identifies OpenCart by config.php + system/config.php"
check_value "opencart" "$(detect_cms_type "$opencart_dir")"

test_start "select_cms_type resolves numeric and alias inputs for Joomla/OpenCart"
sel_2="$(printf '2\n' | select_cms_type "Pick" 2>/dev/null)"
sel_3="$(printf '3\n' | select_cms_type "Pick" 2>/dev/null)"
sel_jml="$(printf 'jml\n' | select_cms_type "Pick" 2>/dev/null)"
sel_oc="$(printf 'oc\n' | select_cms_type "Pick" 2>/dev/null)"
if [[ "$sel_2" == "joomla" ]] && [[ "$sel_3" == "opencart" ]] \
   && [[ "$sel_jml" == "joomla" ]] && [[ "$sel_oc" == "opencart" ]]; then
    test_pass
else
    test_fail "sel_2='$sel_2' sel_3='$sel_3' jml='$sel_jml' oc='$sel_oc'"
fi

# =================================================================
# SECTION B: configure_cms_for_ddev & db_post_import_cms
# =================================================================

echo ""
echo "${TEST_CYAN}=== CMS Config Patching & Post-Import Cache Flush ===${TEST_RESET}"

test_start "configure_cms_for_ddev patches Joomla configuration.php (DB + live_site)"
j_cfg_proj="$TEST_TEMP_DIR/cfg_joomla"
mkdir -p "$j_cfg_proj"
cat > "$j_cfg_proj/configuration.php" << 'PHPEOF'
<?php
class JConfig {
    public $host = '10.0.0.5';
    public $user = 'prod_user';
    public $password = 'prod_secret';
    public $db = 'prod_joomla_db';
    public $live_site = 'https://prod-joomla.by';
}
PHPEOF
configure_cms_for_ddev "$j_cfg_proj" "joomla" "https://mysite.lo" >/dev/null 2>&1
if grep -qF "public \$host = 'db';" "$j_cfg_proj/configuration.php" \
   && grep -qF "public \$user = 'db';" "$j_cfg_proj/configuration.php" \
   && grep -qF "public \$password = 'db';" "$j_cfg_proj/configuration.php" \
   && grep -qF "public \$db = 'db';" "$j_cfg_proj/configuration.php" \
   && grep -qF "public \$live_site = 'https://mysite.lo';" "$j_cfg_proj/configuration.php"; then
    test_pass
else
    test_fail "Joomla configuration.php not patched properly"
fi

test_start "configure_cms_for_ddev patches OpenCart config.php and admin/config.php"
oc_cfg_proj="$TEST_TEMP_DIR/cfg_opencart"
mkdir -p "$oc_cfg_proj/admin"
cat > "$oc_cfg_proj/config.php" << 'PHPEOF'
<?php
define('DB_HOSTNAME', '127.0.0.1');
define('DB_USERNAME', 'oc_user');
define('DB_PASSWORD', 'oc_pass');
define('DB_DATABASE', 'oc_prod');
PHPEOF
cp "$oc_cfg_proj/config.php" "$oc_cfg_proj/admin/config.php"
configure_cms_for_ddev "$oc_cfg_proj" "opencart" "https://oc.lo" >/dev/null 2>&1
if grep -qF "'DB_HOSTNAME', 'db'" "$oc_cfg_proj/config.php" \
   && grep -qF "'DB_DATABASE', 'db'" "$oc_cfg_proj/config.php" \
   && grep -qF "'DB_USERNAME', 'db'" "$oc_cfg_proj/admin/config.php" \
   && grep -qF "'DB_PASSWORD', 'db'" "$oc_cfg_proj/admin/config.php" \
   && grep -qF "'DB_DATABASE', 'db'" "$oc_cfg_proj/admin/config.php"; then
    test_pass
else
    test_fail "OpenCart config.php or admin/config.php not patched"
fi

test_start "configure_cms_for_ddev also patches ocStore configs"
ocs_cfg_proj="$TEST_TEMP_DIR/cfg_ocstore"
mkdir -p "$ocs_cfg_proj/admin"
cat > "$ocs_cfg_proj/config.php" << 'PHPEOF'
<?php
define('DB_HOSTNAME', 'localhost');
define('DB_USERNAME', 'ocs_user');
define('DB_PASSWORD', 'ocs_pass');
define('DB_DATABASE', 'ocs_prod');
PHPEOF
cp "$ocs_cfg_proj/config.php" "$ocs_cfg_proj/admin/config.php"
configure_cms_for_ddev "$ocs_cfg_proj" "ocstore" "https://ocs.lo" >/dev/null 2>&1
if grep -qF "'DB_DATABASE', 'db'" "$ocs_cfg_proj/config.php" \
   && grep -qF "'DB_DATABASE', 'db'" "$ocs_cfg_proj/admin/config.php"; then
    test_pass
else
    test_fail "ocStore config patching skipped or failed"
fi

test_start "db_post_import_cms flushes Joomla cache/ and administrator/cache/ preserving index.html"
j_cache_proj="$TEST_TEMP_DIR/cache_joomla"
mkdir -p "$j_cache_proj/cache/page" "$j_cache_proj/administrator/cache/mod"
touch "$j_cache_proj/cache/index.html" "$j_cache_proj/cache/page/item.cache"
touch "$j_cache_proj/administrator/cache/index.html" "$j_cache_proj/administrator/cache/mod/admin.cache"
db_post_import_cms "$j_cache_proj" "joomla" >/dev/null 2>&1
if [[ -f "$j_cache_proj/cache/index.html" ]] \
   && [[ -f "$j_cache_proj/administrator/cache/index.html" ]] \
   && [[ ! -e "$j_cache_proj/cache/page/item.cache" ]] \
   && [[ ! -e "$j_cache_proj/administrator/cache/mod/admin.cache" ]]; then
    test_pass
else
    test_fail "Joomla cache cleanup failed"
fi

test_start "db_post_import_cms flushes OpenCart & ocStore cache preserving index.html"
all_oc_ok=true
for t_type in opencart ocstore; do
    oc_c="$TEST_TEMP_DIR/cache_${t_type}"
    mkdir -p "$oc_c/system/storage/cache" "$oc_c/system/storage/modification/catalog"
    touch "$oc_c/system/storage/cache/index.html" "$oc_c/system/storage/cache/cache.test"
    touch "$oc_c/system/storage/modification/index.html" "$oc_c/system/storage/modification/catalog/mod.php"
    db_post_import_cms "$oc_c" "$t_type" >/dev/null 2>&1
    if [[ ! -f "$oc_c/system/storage/cache/index.html" ]] \
       || [[ ! -f "$oc_c/system/storage/modification/index.html" ]] \
       || [[ -e "$oc_c/system/storage/cache/cache.test" ]] \
       || [[ -e "$oc_c/system/storage/modification/catalog/mod.php" ]]; then
        all_oc_ok=false
    fi
done
if [[ "$all_oc_ok" == true ]]; then test_pass; else test_fail "OpenCart/ocStore cache flush broken"; fi

# =================================================================
# SECTION C: Command Integration Flows (deploy, refresh, migrate, to-prod)
# =================================================================

echo ""
echo "${TEST_CYAN}=== Command Flows (mocked DDEV) ===${TEST_RESET}"

test_start "cmd_deploy Joomla: configures DDEV + configuration.php + serialization-safe URL replace"
dep_proj="$TEST_TEMP_DIR/ws/joomshop"
mkdir -p "$dep_proj/administrator" "$dep_proj/components"
cat > "$dep_proj/configuration.php" << 'PHPEOF'
<?php
class JConfig {
    public $host = 'localhost';
    public $user = 'prod';
    public $password = 'secret';
    public $db = 'joomshop_prod';
    public $live_site = 'https://joomshop.by';
}
PHPEOF
cat > "$TEST_TEMP_DIR/db_prod/joomshop_prod.sql" << 'SQLEOF'
-- Joomla dump
INSERT INTO jos_extensions VALUES (1, 'a:1:{s:3:"url";s:19:"https://joomshop.by";}');
SQLEOF
rm -f "$CMS_MOCK_LOG"
rc_dep=0
# shellcheck disable=SC2030,SC2031
(
    export PATH="$CMS_MOCK_BIN:$PATH"
    cmd_deploy --project-name joomshop --cms-type joomla \
        --db-file joomshop_prod --prod-url https://joomshop.by \
        --php-version 8.1 --db-type mariadb --db-version 10.6 -y </dev/null
) >/dev/null 2>&1 || rc_dep=$?
if [[ "$rc_dep" -eq 0 ]] \
   && grep -qF "public \$db = 'db';" "$dep_proj/configuration.php" \
   && grep -qF "public \$live_site = 'https://joomshop.lo';" "$dep_proj/configuration.php" \
   && [[ -f "$dep_proj/.dpx_last_imported.sql" ]] \
   && grep -qF 'https://joomshop.lo' "$dep_proj/.dpx_last_imported.sql" \
   && ! grep -qF 'https://joomshop.by' "$dep_proj/.dpx_last_imported.sql"; then
    test_pass
else
    test_fail "rc=$rc_dep imported=$(cat "$dep_proj/.dpx_last_imported.sql" 2>/dev/null)"
fi

test_start "cmd_refresh OpenCart: picks dump by DB_DATABASE from config.php, imports + flushes cache"
ref_proj="$TEST_TEMP_DIR/ws/ocsite"
mkdir -p "$ref_proj/.ddev" "$ref_proj/system/storage/cache" "$ref_proj/system/storage/modification"
cat > "$ref_proj/.ddev/config.yaml" << 'YAML'
name: ocsite
type: php
php_version: "8.1"
YAML
cat > "$ref_proj/config.php" << 'PHPEOF'
<?php
define('DB_HOSTNAME', 'db');
define('DB_DATABASE', 'oc_custom_prod');
PHPEOF
echo '<?php' > "$ref_proj/system/config.php"
touch "$ref_proj/system/storage/cache/index.html" "$ref_proj/system/storage/cache/stale.cache"
cat > "$TEST_TEMP_DIR/db_prod/oc_custom_prod_2026-12-01_10-00-00.sql" << 'SQLEOF'
INSERT INTO oc_setting VALUES (1, 'config_url', 'https://ocsite.by');
SQLEOF
rm -f "$CMS_MOCK_LOG"
rc_ref=0
# shellcheck disable=SC2030,SC2031
(
    export PATH="$CMS_MOCK_BIN:$PATH"
    export DPX_MOCK_RUNNING="ocsite"
    printf '1\n' | cmd_refresh --project-name ocsite --cms-type opencart \
        --prod-url https://ocsite.by -y
) >/dev/null 2>&1 || rc_ref=$?
if [[ "$rc_ref" -eq 0 ]] \
   && [[ -f "$ref_proj/.dpx_last_imported.sql" ]] \
   && grep -qF 'https://ocsite.lo' "$ref_proj/.dpx_last_imported.sql" \
   && [[ -f "$ref_proj/system/storage/cache/index.html" ]] \
   && [[ ! -e "$ref_proj/system/storage/cache/stale.cache" ]]; then
    test_pass
else
    test_fail "rc=$rc_ref"
fi

test_start "cmd_migrate OpenCart: auto-detects old URL from config.php, patches config + replaces URL"
dev_src="$TEST_TEMP_DIR/devilbox/data/legacy-oc"
mkdir -p "$dev_src/admin" "$dev_src/system"
cat > "$dev_src/config.php" << 'PHPEOF'
<?php
define('HTTP_SERVER', 'https://legacy-shop.loc/');
define('DB_HOSTNAME', '127.0.0.1');
define('DB_USERNAME', 'root');
define('DB_PASSWORD', '');
define('DB_DATABASE', 'legacy_oc_db');
PHPEOF
cp "$dev_src/config.php" "$dev_src/admin/config.php"
echo '<?php' > "$dev_src/system/config.php"

cat > "$CMS_MOCK_BIN/docker-compose" << 'EOF'
#!/usr/bin/env bash
if [[ "$*" == *"mysqldump"* ]]; then
    cat << 'SQLEOF'
INSERT INTO oc_setting VALUES (1, 'config_url', 'https://legacy-shop.loc');
SQLEOF
fi
exit 0
EOF
chmod +x "$CMS_MOCK_BIN/docker-compose"

rc_mig=0
# shellcheck disable=SC2030,SC2031
(
    export PATH="$CMS_MOCK_BIN:$PATH"
    cmd_migrate --cms-type opencart --project-name migoc \
        --devilbox-folder legacy-oc --php-version 8.1 \
        --devilbox-php 7 --db-type mysql --db-version 5.7 \
        --db-name legacy_oc_db -y </dev/null
) >/dev/null 2>&1 || rc_mig=$?
mig_proj="$TEST_TEMP_DIR/ws/migoc"
if [[ "$rc_mig" -eq 0 ]] \
   && grep -qF "'DB_DATABASE', 'db'" "$mig_proj/config.php" \
   && grep -qF "'DB_DATABASE', 'db'" "$mig_proj/admin/config.php" \
   && [[ -f "$mig_proj/.dpx_last_imported.sql" ]] \
   && grep -qF 'https://migoc.lo' "$mig_proj/.dpx_last_imported.sql" \
   && ! grep -qF 'https://legacy-shop.loc' "$mig_proj/.dpx_last_imported.sql"; then
    test_pass
else
    test_fail "rc=$rc_mig"
fi

test_start "cmd_to_prod Joomla: exports DB cleanly without WP-CLI errors"
tp_proj="$TEST_TEMP_DIR/ws/joomtoprod"
create_fake_joomla_project "$tp_proj" "joomtoprod" >/dev/null
rc_tp=0
# shellcheck disable=SC2030,SC2031
(
    export PATH="$CMS_MOCK_BIN:$PATH"
    export DPX_MOCK_RUNNING="joomtoprod"
    cmd_to_prod --project-name joomtoprod --cms-type joomla --prod-url https://joomtoprod.by -y </dev/null
) >/dev/null 2>&1 || rc_tp=$?
tp_export=$(find "$TEST_TEMP_DIR/db_prod" -maxdepth 1 -name 'joomtoprod_TO_PROD_*.sql' 2>/dev/null | head -1)
if [[ "$rc_tp" -eq 0 ]] && [[ -n "$tp_export" ]] && [[ -s "$tp_export" ]]; then
    test_pass
else
    test_fail "rc=$rc_tp export='$tp_export'"
fi

# =================================================================
# SUMMARIES
# =================================================================

print_test_summary
cleanup_temp_dir
exit $(( TESTS_FAILED > 0 ))
