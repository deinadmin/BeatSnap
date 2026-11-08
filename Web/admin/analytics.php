<?php
declare(strict_types=1);

require dirname(__DIR__) . '/includes/bootstrap.php';
require dirname(__DIR__) . '/includes/admin_layout.php';

$admin = require_admin();
$f = analytics_filters($_GET);

$totals = analytics_totals($f);
$series = analytics_series($f);
$places = analytics_places($f);
$versions = analytics_versions($f);
$recent = analytics_recent($f);
$tracked = (string) db()->query('SELECT MIN(occurred_at) FROM download_events')->fetchColumn();

$ranges = ['7d' => '7 days', '30d' => '30 days', '90d' => '90 days', '12m' => '12 months', 'all' => 'All time'];
$filtered = $f['source'] || $f['version'] || $f['country'];
$update = $totals['total'] > 0 ? round($totals['update'] / $totals['total'] * 100) : 0;

admin_header('Analytics', $admin, 'analytics');
?>
<div class="page-head">
    <div>
        <h1>Analytics</h1>
        <p class="muted">
            <?= e(format_date($f['from'])) ?> – <?= e(format_date($f['to'])) ?>
            <?php if ($filtered): ?> · <a href="<?= e(analytics_url(['range' => $f['range'], 'from' => $f['from'], 'to' => $f['to']] + array_fill_keys(['source', 'version', 'country', 'region', 'city'], null))) ?>">Clear filters</a><?php endif; ?>
        </p>
    </div>
    <nav class="segmented" aria-label="Date range">
        <?php foreach ($ranges as $key => $label): ?>
            <a href="<?= e(analytics_url($f, ['range' => $key])) ?>"<?= $f['range'] === $key ? ' aria-current="page"' : '' ?>><?= e($label) ?></a>
        <?php endforeach; ?>
    </nav>
</div>

<form class="filters" method="get" action="analytics.php" data-autosubmit>
    <input type="hidden" name="range" value="<?= e($f['range']) ?>" data-range>
    <label class="filter">
        <span>From</span>
        <input type="date" name="from" value="<?= e($f['from']) ?>" max="<?= e(date('Y-m-d')) ?>">
    </label>
    <label class="filter">
        <span>To</span>
        <input type="date" name="to" value="<?= e($f['to']) ?>" max="<?= e(date('Y-m-d')) ?>">
    </label>
    <label class="filter">
        <span>Source</span>
        <select name="source">
            <option value="">All</option>
            <option value="web"<?= $f['source'] === 'web' ? ' selected' : '' ?>>Website</option>
            <option value="update"<?= $f['source'] === 'update' ? ' selected' : '' ?>>Auto-update</option>
        </select>
    </label>
    <label class="filter">
        <span>Version</span>
        <select name="version">
            <option value="">All</option>
            <?php foreach (analytics_options($f, 'version') as $v): ?>
                <option<?= $f['version'] === $v ? ' selected' : '' ?>><?= e((string) $v) ?></option>
            <?php endforeach; ?>
        </select>
    </label>
    <label class="filter">
        <span>Country</span>
        <select name="country" data-resets="region,city">
            <option value="">All</option>
            <?php foreach (analytics_options($f, 'country') as $cc): ?>
                <option value="<?= e((string) $cc) ?>"<?= $f['country'] === $cc ? ' selected' : '' ?>><?= flag_emoji($cc) ?> <?= e(country_name($cc)) ?></option>
            <?php endforeach; ?>
        </select>
    </label>
    <?php if ($f['country']): ?>
        <label class="filter">
            <span>Region</span>
            <select name="region" data-resets="city">
                <option value="">All</option>
                <?php foreach (analytics_options($f, 'region') as $region): ?>
                    <option<?= $f['region'] === $region ? ' selected' : '' ?>><?= e((string) $region) ?></option>
                <?php endforeach; ?>
            </select>
        </label>
    <?php endif; ?>
    <?php if ($f['region']): ?>
        <label class="filter">
            <span>City</span>
            <select name="city">
                <option value="">All</option>
                <?php foreach (analytics_options($f, 'city') as $city): ?>
                    <option<?= $f['city'] === $city ? ' selected' : '' ?>><?= e((string) $city) ?></option>
                <?php endforeach; ?>
            </select>
        </label>
    <?php endif; ?>
    <noscript><button class="button" type="submit">Apply</button></noscript>
</form>

<section class="stats stats--4">
    <div class="stat">
        <span class="stat__label">Downloads</span>
        <span class="stat__value"><?= number_format($totals['total']) ?></span>
        <span class="stat__detail">In this period</span>
    </div>
    <div class="stat">
        <span class="stat__label"><i class="dot dot--web"></i> Website</span>
        <span class="stat__value"><?= number_format($totals['web']) ?></span>
        <span class="stat__detail">New installs and manual downloads</span>
    </div>
    <div class="stat">
        <span class="stat__label"><i class="dot dot--update"></i> Auto-update</span>
        <span class="stat__value"><?= number_format($totals['update']) ?></span>
        <span class="stat__detail"><?= $update ?>% of downloads</span>
    </div>
    <div class="stat">
        <span class="stat__label">Countries</span>
        <span class="stat__value"><?= number_format($totals['countries']) ?></span>
        <span class="stat__detail">With at least one download</span>
    </div>
</section>

<section class="card">
    <header class="card__head">
        <h2>Downloads over time</h2>
        <span class="legend">
            <span><i class="dot dot--web"></i>Website</span>
            <span><i class="dot dot--update"></i>Auto-update</span>
        </span>
    </header>
    <?= chart_columns($series) ?>
</section>

<div class="split">
    <section class="card">
        <header class="card__head">
            <h2><?= e($places['title']) ?></h2>
            <?php if ($places['level'] !== 'country'): ?>
                <a href="<?= e(analytics_url($f, $places['level'] === 'city' ? ['region' => null, 'city' => null] : ['country' => null, 'region' => null, 'city' => null])) ?>">‹ Back</a>
            <?php endif; ?>
        </header>
        <?= chart_bars(
            $places['rows'],
            function (array $row) use ($f, $places): ?string {
                if ($row['value'] === null) {
                    return null;
                }
                return match ($places['level']) {
                    'country' => analytics_url($f, ['country' => $row['value'], 'region' => null, 'city' => null]),
                    'region'  => analytics_url($f, ['region' => $row['value'], 'city' => null]),
                    default   => analytics_url($f, ['city' => $row['value']]),
                };
            }
        ) ?>
        <?php if ($places['level'] === 'country' && count($places['rows']) === 1 && $places['rows'][0]['value'] === null): ?>
            <p class="card__note">Locations come from your CDN or host (see Web/README.md); none was reported yet.</p>
        <?php else: ?>
            <p class="card__note">Click a row to filter by it.</p>
        <?php endif; ?>
    </section>

    <section class="card">
        <header class="card__head"><h2>Versions</h2></header>
        <?= chart_bars($versions, fn (array $row): string => analytics_url($f, ['version' => $row['label']])) ?>

        <header class="card__head card__head--spaced"><h2>Source</h2></header>
        <?php if ($totals['total'] > 0): ?>
            <div class="split-bar" role="img" aria-label="<?= $update ?>% auto-update">
                <span class="split-bar__web" style="flex:<?= $totals['web'] ?>"></span>
                <span class="split-bar__update" style="flex:<?= $totals['update'] ?>"></span>
            </div>
            <p class="card__note">
                <?= number_format($totals['web']) ?> from the website · <?= number_format($totals['update']) ?> from Sparkle updates
            </p>
        <?php else: ?>
            <p class="muted analytics-empty">No downloads in this selection.</p>
        <?php endif; ?>
    </section>
</div>

<h2 class="group-title">Recent downloads</h2>
<?php if ($recent): ?>
    <section class="group">
        <?php foreach ($recent as $event): ?>
            <div class="row">
                <div class="row__main">
                    <div class="row__title">
                        <?= flag_emoji($event['country']) ?>
                        <?= e(implode(', ', array_filter([$event['city'], $event['region'], $event['country'] ? country_name($event['country']) : null])) ?: 'Unknown location') ?>
                    </div>
                    <div class="row__meta">
                        <span><?= e(date('j M Y, H:i', strtotime((string) $event['occurred_at']))) ?></span>
                        <span>Version <?= e((string) $event['version']) ?></span>
                    </div>
                </div>
                <span class="badge <?= $event['source'] === 'update' ? 'badge--purple' : 'badge--blue' ?>"><?= $event['source'] === 'update' ? 'Auto-update' : 'Website' ?></span>
            </div>
        <?php endforeach; ?>
    </section>
<?php else: ?>
    <section class="empty">
        <h2>No downloads yet</h2>
        <p class="muted">
            <?= $tracked !== '' ? 'Nothing matches these filters.' : 'Individual downloads are recorded from now on.' ?>
        </p>
    </section>
<?php endif; ?>
<p class="group-footnote">
    <?= $tracked !== '' ? 'Tracking since ' . e(format_date($tracked)) . '. ' : '' ?>
    Only the coarse location reported by your host is stored — never IP addresses. Downloads counted before analytics existed appear on the Releases page only.
</p>
<?php admin_footer();
