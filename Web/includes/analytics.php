<?php
declare(strict_types=1);

defined('BEATSNAP') || exit;

/* ------------------------------------------------------------------ location */

/** First non-empty value among request headers / server variables. */
function request_value(string ...$names): string
{
    foreach ($names as $name) {
        $key = 'HTTP_' . strtoupper(str_replace('-', '_', $name));
        $value = $_SERVER[$key] ?? $_SERVER[$name] ?? getenv($name) ?: '';
        if (is_string($value) && trim($value) !== '') {
            return trim($value);
        }
    }
    return '';
}

function clean_place(string $value): ?string
{
    $value = trim(preg_replace('/[\x00-\x1F\x7F]/', '', rawurldecode($value)) ?? '');
    if ($value === '' || strtolower($value) === 'unknown') {
        return null;
    }
    return function_exists('mb_substr') ? mb_substr($value, 0, 80) : substr($value, 0, 80);
}

/**
 * The coarse location a CDN or the web server reports for this request. The IP address is
 * never stored. Without a geo-aware layer in front of the site (Cloudflare, CloudFront,
 * Vercel, App Engine, mod_maxminddb …) every value is null and downloads show as "Unknown".
 *
 * @return array{country: ?string, region: ?string, city: ?string}
 */
function request_location(): array
{
    $country = strtoupper(request_value(
        'CF-IPCountry', 'CloudFront-Viewer-Country', 'X-Vercel-IP-Country', 'X-AppEngine-Country',
        'X-Country-Code', 'X-Geo-Country', 'GEOIP_COUNTRY_CODE', 'MM_COUNTRY_CODE'
    ));
    if (!preg_match('/^[A-Z]{2}$/', $country) || in_array($country, ['XX', 'T1', 'ZZ'], true)) {
        $country = '';
    }
    if ($country === '') {
        return ['country' => null, 'region' => null, 'city' => null];
    }

    return [
        'country' => $country,
        'region'  => clean_place(request_value(
            'CF-Region', 'CloudFront-Viewer-Country-Region-Name', 'X-Vercel-IP-Country-Region',
            'X-AppEngine-Region', 'X-Region', 'GEOIP_REGION_NAME'
        )),
        'city'    => clean_place(request_value(
            'CF-IPCity', 'CloudFront-Viewer-City', 'X-Vercel-IP-City', 'X-AppEngine-City',
            'X-City', 'GEOIP_CITY'
        )),
    ];
}

function country_name(?string $code): string
{
    static $names = null;
    if ($names === null) {
        $names = [];
        foreach (explode('|', COUNTRY_LIST) as $entry) {
            [$cc, $name] = explode(':', $entry, 2);
            $names[$cc] = $name;
        }
    }
    return $code === null || $code === '' ? 'Unknown' : ($names[$code] ?? $code);
}

function flag_emoji(?string $code): string
{
    if ($code === null || !preg_match('/^[A-Z]{2}$/', $code)) {
        return '🌐';
    }
    $flag = '';
    foreach (str_split($code) as $letter) {
        $flag .= html_entity_decode('&#' . (0x1F1E6 + ord($letter) - 65) . ';', ENT_NOQUOTES, 'UTF-8');
    }
    return $flag;
}

const COUNTRY_LIST = 'AD:Andorra|AE:United Arab Emirates|AF:Afghanistan|AG:Antigua & Barbuda|AI:Anguilla|AL:Albania|AM:Armenia|AO:Angola|AR:Argentina|AS:American Samoa|AT:Austria|AU:Australia|AW:Aruba|AX:Åland Islands|AZ:Azerbaijan|BA:Bosnia & Herzegovina|BB:Barbados|BD:Bangladesh|BE:Belgium|BF:Burkina Faso|BG:Bulgaria|BH:Bahrain|BI:Burundi|BJ:Benin|BL:St. Barthélemy|BM:Bermuda|BN:Brunei|BO:Bolivia|BQ:Caribbean Netherlands|BR:Brazil|BS:Bahamas|BT:Bhutan|BW:Botswana|BY:Belarus|BZ:Belize|CA:Canada|CD:Congo (DRC)|CF:Central African Republic|CG:Congo (Republic)|CH:Switzerland|CI:Côte d’Ivoire|CK:Cook Islands|CL:Chile|CM:Cameroon|CN:China|CO:Colombia|CR:Costa Rica|CU:Cuba|CV:Cape Verde|CW:Curaçao|CY:Cyprus|CZ:Czechia|DE:Germany|DJ:Djibouti|DK:Denmark|DM:Dominica|DO:Dominican Republic|DZ:Algeria|EC:Ecuador|EE:Estonia|EG:Egypt|ER:Eritrea|ES:Spain|ET:Ethiopia|FI:Finland|FJ:Fiji|FO:Faroe Islands|FR:France|GA:Gabon|GB:United Kingdom|GD:Grenada|GE:Georgia|GF:French Guiana|GG:Guernsey|GH:Ghana|GI:Gibraltar|GL:Greenland|GM:Gambia|GN:Guinea|GP:Guadeloupe|GQ:Equatorial Guinea|GR:Greece|GT:Guatemala|GU:Guam|GW:Guinea-Bissau|GY:Guyana|HK:Hong Kong|HN:Honduras|HR:Croatia|HT:Haiti|HU:Hungary|ID:Indonesia|IE:Ireland|IL:Israel|IM:Isle of Man|IN:India|IQ:Iraq|IR:Iran|IS:Iceland|IT:Italy|JE:Jersey|JM:Jamaica|JO:Jordan|JP:Japan|KE:Kenya|KG:Kyrgyzstan|KH:Cambodia|KI:Kiribati|KM:Comoros|KN:St. Kitts & Nevis|KP:North Korea|KR:South Korea|KW:Kuwait|KY:Cayman Islands|KZ:Kazakhstan|LA:Laos|LB:Lebanon|LC:St. Lucia|LI:Liechtenstein|LK:Sri Lanka|LR:Liberia|LS:Lesotho|LT:Lithuania|LU:Luxembourg|LV:Latvia|LY:Libya|MA:Morocco|MC:Monaco|MD:Moldova|ME:Montenegro|MF:St. Martin|MG:Madagascar|MH:Marshall Islands|MK:North Macedonia|ML:Mali|MM:Myanmar|MN:Mongolia|MO:Macao|MP:Northern Mariana Islands|MQ:Martinique|MR:Mauritania|MS:Montserrat|MT:Malta|MU:Mauritius|MV:Maldives|MW:Malawi|MX:Mexico|MY:Malaysia|MZ:Mozambique|NA:Namibia|NC:New Caledonia|NE:Niger|NG:Nigeria|NI:Nicaragua|NL:Netherlands|NO:Norway|NP:Nepal|NR:Nauru|NZ:New Zealand|OM:Oman|PA:Panama|PE:Peru|PF:French Polynesia|PG:Papua New Guinea|PH:Philippines|PK:Pakistan|PL:Poland|PM:St. Pierre & Miquelon|PR:Puerto Rico|PS:Palestine|PT:Portugal|PW:Palau|PY:Paraguay|QA:Qatar|RE:Réunion|RO:Romania|RS:Serbia|RU:Russia|RW:Rwanda|SA:Saudi Arabia|SB:Solomon Islands|SC:Seychelles|SD:Sudan|SE:Sweden|SG:Singapore|SI:Slovenia|SK:Slovakia|SL:Sierra Leone|SM:San Marino|SN:Senegal|SO:Somalia|SR:Suriname|SS:South Sudan|ST:São Tomé & Príncipe|SV:El Salvador|SX:Sint Maarten|SY:Syria|SZ:Eswatini|TC:Turks & Caicos Islands|TD:Chad|TG:Togo|TH:Thailand|TJ:Tajikistan|TL:Timor-Leste|TM:Turkmenistan|TN:Tunisia|TO:Tonga|TR:Türkiye|TT:Trinidad & Tobago|TV:Tuvalu|TW:Taiwan|TZ:Tanzania|UA:Ukraine|UG:Uganda|US:United States|UY:Uruguay|UZ:Uzbekistan|VA:Vatican City|VC:St. Vincent & Grenadines|VE:Venezuela|VG:British Virgin Islands|VI:U.S. Virgin Islands|VN:Vietnam|VU:Vanuatu|WS:Samoa|XK:Kosovo|YE:Yemen|YT:Mayotte|ZA:South Africa|ZM:Zambia|ZW:Zimbabwe';

/* ------------------------------------------------------------------ filters */

/**
 * @return array{range: string, from: string, to: string, source: ?string, version: ?string,
 *               country: ?string, region: ?string, city: ?string}
 */
function analytics_filters(array $query): array
{
    $today = new DateTimeImmutable('today');
    $range = (string) ($query['range'] ?? '30d');
    if (!in_array($range, ['7d', '30d', '90d', '12m', 'all', 'custom'], true)) {
        $range = '30d';
    }

    $date = static function (mixed $value): ?DateTimeImmutable {
        return is_string($value) ? (DateTimeImmutable::createFromFormat('!Y-m-d', $value) ?: null) : null;
    };

    $to = $today;
    switch ($range) {
        case '7d':  $from = $today->modify('-6 days'); break;
        case '90d': $from = $today->modify('-89 days'); break;
        case '12m': $from = $today->modify('first day of this month')->modify('-11 months'); break;
        case 'all':
            $first = db()->query('SELECT MIN(occurred_at) FROM download_events')->fetchColumn();
            $from = $first ? new DateTimeImmutable(substr((string) $first, 0, 10)) : $today->modify('-29 days');
            break;
        case 'custom':
            $from = $date($query['from'] ?? null);
            $to = $date($query['to'] ?? null) ?? $today;
            if (!$from) {
                $from = $to->modify('-29 days');
            }
            if ($from > $to) {
                [$from, $to] = [$to, $from];
            }
            break;
        default:    $from = $today->modify('-29 days');
    }

    $text = static function (mixed $value): ?string {
        return is_string($value) && trim($value) !== '' ? (clean_place($value) ?? null) : null;
    };
    $source = $query['source'] ?? '';
    $version = $query['version'] ?? '';
    $country = strtoupper((string) ($query['country'] ?? ''));

    $filters = [
        'range'   => $range,
        'from'    => $from->format('Y-m-d'),
        'to'      => $to->format('Y-m-d'),
        'source'  => in_array($source, ['web', 'update'], true) ? $source : null,
        'version' => is_string($version) && preg_match(VERSION_PATTERN, $version) ? $version : null,
        'country' => preg_match('/^[A-Z]{2}$/', $country) ? $country : null,
        'region'  => $text($query['region'] ?? null),
        'city'    => $text($query['city'] ?? null),
    ];
    // A region only makes sense inside a country, and a city inside a region.
    if ($filters['country'] === null) {
        $filters['region'] = $filters['city'] = null;
    } elseif ($filters['region'] === null) {
        $filters['city'] = null;
    }
    return $filters;
}

/** URL of the analytics page with some filters replaced. */
function analytics_url(array $filters, array $change = []): string
{
    $params = array_merge($filters, $change);
    if (($params['range'] ?? '') !== 'custom') {
        unset($params['from'], $params['to']);
    }
    if (($params['range'] ?? '') === '30d') {
        unset($params['range']);
    }
    $params = array_filter($params, static fn ($value) => $value !== null && $value !== '');
    return 'analytics.php' . ($params ? '?' . http_build_query($params) : '');
}

/**
 * @param list<string> $skip Filters to leave out (used to list the options of a filter).
 * @return array{0: string, 1: list<mixed>}
 */
function analytics_where(array $filters, array $skip = []): array
{
    $sql = ['occurred_at >= ?', 'occurred_at < ?'];
    $args = [
        $filters['from'] . ' 00:00:00',
        (new DateTimeImmutable($filters['to']))->modify('+1 day')->format('Y-m-d') . ' 00:00:00',
    ];
    foreach (['source', 'version', 'country', 'region', 'city'] as $key) {
        if ($filters[$key] !== null && !in_array($key, $skip, true)) {
            $sql[] = "{$key} = ?";
            $args[] = $filters[$key];
        }
    }
    return [implode(' AND ', $sql), $args];
}

function analytics_rows(string $sql, array $args = []): array
{
    $statement = db()->prepare($sql);
    $statement->execute($args);
    return $statement->fetchAll();
}

/* ------------------------------------------------------------------ queries */

/** @return array{total: int, web: int, update: int, countries: int} */
function analytics_totals(array $filters): array
{
    [$where, $args] = analytics_where($filters);
    $row = analytics_rows(
        "SELECT COUNT(*) AS total,
                COALESCE(SUM(source = 'web'), 0) AS web,
                COALESCE(SUM(source = 'update'), 0) AS upd,
                COUNT(DISTINCT country) AS countries
           FROM download_events WHERE {$where}",
        $args
    )[0];
    return ['total' => (int) $row['total'], 'web' => (int) $row['web'], 'update' => (int) $row['upd'], 'countries' => (int) $row['countries']];
}

/**
 * Downloads per day (or per month for long ranges), zero-filled.
 *
 * @return array{unit: string, buckets: list<array{key: string, label: string, web: int, update: int}>}
 */
function analytics_series(array $filters): array
{
    $from = new DateTimeImmutable($filters['from']);
    $to = new DateTimeImmutable($filters['to']);
    $unit = $from->diff($to)->days > 92 ? 'month' : 'day';
    $length = $unit === 'month' ? 7 : 10;

    [$where, $args] = analytics_where($filters);
    $counts = [];
    foreach (analytics_rows(
        "SELECT substr(occurred_at, 1, {$length}) AS bucket, source, COUNT(*) AS c
           FROM download_events WHERE {$where} GROUP BY bucket, source",
        $args
    ) as $row) {
        $counts[$row['bucket']][$row['source']] = (int) $row['c'];
    }

    $buckets = [];
    if ($unit === 'month') {
        for ($cursor = $from->modify('first day of this month'); $cursor <= $to; $cursor = $cursor->modify('+1 month')) {
            $key = $cursor->format('Y-m');
            $buckets[] = ['key' => $key, 'label' => $cursor->format('M Y'), 'web' => $counts[$key]['web'] ?? 0, 'update' => $counts[$key]['update'] ?? 0];
        }
    } else {
        for ($cursor = $from; $cursor <= $to; $cursor = $cursor->modify('+1 day')) {
            $key = $cursor->format('Y-m-d');
            $buckets[] = ['key' => $key, 'label' => $cursor->format('D j M'), 'web' => $counts[$key]['web'] ?? 0, 'update' => $counts[$key]['update'] ?? 0];
        }
    }
    return ['unit' => $unit, 'buckets' => $buckets];
}

/**
 * Drill-down list: countries, then the regions of the chosen country, then its cities.
 *
 * @return array{title: string, level: string, rows: list<array{label: string, value: ?string, count: int, flag: string}>}
 */
function analytics_places(array $filters): array
{
    if ($filters['region'] !== null) {
        $level = 'city';
        $title = 'Cities in ' . $filters['region'];
    } elseif ($filters['country'] !== null) {
        $level = 'region';
        $title = 'Regions in ' . country_name($filters['country']);
    } else {
        $level = 'country';
        $title = 'Countries';
    }

    // The list shows everything inside the current level, so that level's own filter is not applied.
    $skip = ['country' => ['country', 'region', 'city'], 'region' => ['region', 'city'], 'city' => ['city']][$level];
    [$where, $args] = analytics_where($filters, $skip);
    $rows = analytics_rows(
        "SELECT {$level} AS place, COUNT(*) AS c FROM download_events WHERE {$where}
          GROUP BY place ORDER BY c DESC, place LIMIT 25",
        $args
    );

    $out = [];
    foreach ($rows as $row) {
        $place = $row['place'] === null || $row['place'] === '' ? null : (string) $row['place'];
        $out[] = [
            'label' => $level === 'country' ? country_name($place) : ($place ?? 'Unknown'),
            'value' => $place,
            'count' => (int) $row['c'],
            'flag'  => $level === 'country' ? flag_emoji($place) : '',
        ];
    }
    return ['title' => $title, 'level' => $level, 'rows' => $out];
}

/** @return list<array{label: string, count: int}> */
function analytics_versions(array $filters): array
{
    [$where, $args] = analytics_where($filters);
    $rows = analytics_rows("SELECT version AS label, COUNT(*) AS count FROM download_events WHERE {$where} GROUP BY version", $args);
    usort($rows, fn ($a, $b) => version_compare((string) $b['label'], (string) $a['label']));
    return array_map(fn ($r) => ['label' => (string) $r['label'], 'count' => (int) $r['count']], $rows);
}

function analytics_recent(array $filters, int $limit = 12): array
{
    [$where, $args] = analytics_where($filters);
    return analytics_rows("SELECT * FROM download_events WHERE {$where} ORDER BY id DESC LIMIT " . (int) $limit, $args);
}

/** Distinct values for a filter dropdown, within the date range and the filters above it. */
function analytics_options(array $filters, string $column): array
{
    $skip = match ($column) {
        'version' => ['version'],
        'country' => ['country', 'region', 'city'],
        'region'  => ['region', 'city'],
        default   => ['city'],
    };
    [$where, $args] = analytics_where($filters, $skip);
    $values = db()->prepare("SELECT DISTINCT {$column} FROM download_events WHERE {$where} AND {$column} IS NOT NULL AND {$column} <> ''");
    $values->execute($args);
    $list = $values->fetchAll(PDO::FETCH_COLUMN);
    if ($column === 'version') {
        usort($list, fn ($a, $b) => version_compare((string) $b, (string) $a));
    } elseif ($column === 'country') {
        usort($list, fn ($a, $b) => strcmp(country_name($a), country_name($b)));
    } else {
        sort($list, SORT_NATURAL | SORT_FLAG_CASE);
    }
    return $list;
}

/* ------------------------------------------------------------------ charts */

/** A round upper bound for the axis: 1, 2, 5 × a power of ten. */
function chart_ceiling(int $max): int
{
    if ($max <= 4) {
        return 4;
    }
    $magnitude = 10 ** (int) floor(log10($max));
    foreach ([1, 2, 2.5, 5, 10] as $step) {
        if ($max <= $step * $magnitude) {
            return (int) ceil($step * $magnitude / 4) * 4;
        }
    }
    return $max;
}

/** Stacked column chart (website + updates) as inline SVG, so it needs no JavaScript. */
function chart_columns(array $series): string
{
    $buckets = $series['buckets'];
    $count = count($buckets);
    $width = 720;
    $height = 240;
    $left = 34;
    $right = 6;
    $top = 10;
    $bottom = 26;
    $plotWidth = $width - $left - $right;
    $plotHeight = $height - $top - $bottom;

    $max = 0;
    foreach ($buckets as $bucket) {
        $max = max($max, $bucket['web'] + $bucket['update']);
    }
    $ceiling = chart_ceiling($max);
    $slot = $plotWidth / max(1, $count);
    $barWidth = max(1.5, min(28, $slot * 0.68));

    $svg = '<svg class="chart" viewBox="0 0 ' . $width . ' ' . $height . '" role="img" aria-label="Downloads over time" preserveAspectRatio="xMidYMid meet">';
    for ($i = 0; $i <= 4; $i++) {
        $value = $ceiling / 4 * $i;
        $y = $top + $plotHeight - $plotHeight * $i / 4;
        $svg .= sprintf('<line class="chart__grid" x1="%d" x2="%d" y1="%.1f" y2="%.1f"/>', $left, $width - $right, $y, $y);
        $svg .= sprintf('<text class="chart__axis" x="%d" y="%.1f" text-anchor="end">%s</text>', $left - 6, $y + 3.5, number_format($value));
    }

    $labelEvery = max(1, (int) ceil($count / 7));
    foreach ($buckets as $i => $bucket) {
        $x = $left + $slot * $i + ($slot - $barWidth) / 2;
        $total = $bucket['web'] + $bucket['update'];
        $title = e($bucket['label'] . ': ' . number_format($total) . ($total === 1 ? ' download' : ' downloads')
            . ($bucket['update'] ? ' (' . number_format($bucket['update']) . ' via update)' : ''));
        $svg .= '<g class="chart__column">';
        // A transparent full-height target keeps tiny columns hoverable.
        $svg .= sprintf('<rect class="chart__hit" x="%.1f" y="%d" width="%.1f" height="%d"><title>%s</title></rect>', $left + $slot * $i, $top, $slot, $plotHeight, $title);
        $web = $plotHeight * $bucket['web'] / $ceiling;
        $update = $plotHeight * $bucket['update'] / $ceiling;
        if ($bucket['web'] > 0) {
            $svg .= sprintf('<rect class="chart__web" x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="2"/>', $x, $top + $plotHeight - $web, $barWidth, $web);
        }
        if ($bucket['update'] > 0) {
            $svg .= sprintf('<rect class="chart__update" x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="2"/>', $x, $top + $plotHeight - $web - $update, $barWidth, $update);
        }
        $svg .= '</g>';
        if ($i % $labelEvery === 0) {
            $short = $series['unit'] === 'month' ? date('M', strtotime($bucket['key'] . '-01')) : date('j M', strtotime($bucket['key']));
            $svg .= sprintf('<text class="chart__axis" x="%.1f" y="%d" text-anchor="middle">%s</text>', $x + $barWidth / 2, $height - 7, e($short));
        }
    }
    return $svg . '</svg>';
}

/** Horizontal bars for a ranked list. Rows with a link filter the page when clicked. */
function chart_bars(array $rows, ?callable $href = null, string $class = ''): string
{
    if (!$rows) {
        return '<p class="muted analytics-empty">No downloads in this selection.</p>';
    }
    $max = max(array_column($rows, 'count'));
    $total = array_sum(array_column($rows, 'count'));
    $html = '<div class="bars ' . e($class) . '">';
    foreach ($rows as $row) {
        $link = $href ? $href($row) : null;
        $label = ($row['flag'] ?? '') !== '' ? '<span class="bars__flag">' . $row['flag'] . '</span>' : '';
        $label .= '<span class="bars__name">' . e($row['label']) . '</span>';
        $inner = '<span class="bars__label">' . $label . '</span>'
            . '<span class="bars__track"><span class="bars__fill" style="width:' . sprintf('%.1f', $row['count'] / $max * 100) . '%"></span></span>'
            . '<span class="bars__value">' . number_format($row['count']) . '<small>' . sprintf('%d%%', round($row['count'] / max(1, $total) * 100)) . '</small></span>';
        $html .= $link !== null
            ? '<a class="bars__row" href="' . e($link) . '">' . $inner . '</a>'
            : '<div class="bars__row">' . $inner . '</div>';
    }
    return $html . '</div>';
}
