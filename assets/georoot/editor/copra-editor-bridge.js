(function installCopraFarmBoundaryEditorBridge() {
    'use strict';

    function send(message) {
        if (window.CopraFarmBoundaryEditorChannel &&
            typeof window.CopraFarmBoundaryEditorChannel.postMessage === 'function') {
            window.CopraFarmBoundaryEditorChannel.postMessage(JSON.stringify(message));
        }
    }

    function isCoordinate(pair) {
        return Array.isArray(pair) && pair.length >= 2 &&
            typeof pair[0] === 'number' && Number.isFinite(pair[0]) &&
            typeof pair[1] === 'number' && Number.isFinite(pair[1]);
    }

    function sameCoordinate(left, right) {
        return left && right && left[0] === right[0] && left[1] === right[1];
    }

    function closedRing(coordinates) {
        if (!Array.isArray(coordinates) || coordinates.length < 3 ||
            !coordinates.every(isCoordinate)) return null;
        const ring = coordinates.map(function (point) { return [point[0], point[1]]; });
        if (!sameCoordinate(ring[0], ring[ring.length - 1])) ring.push([...ring[0]]);
        return ring.length >= 4 ? ring : null;
    }

    function mobileFeatureCollection(coordinates) {
        const ring = closedRing(coordinates);
        if (!ring) throw new Error('The farm boundary needs at least three valid corners.');
        return {
            type: 'FeatureCollection',
            features: [{
                type: 'Feature',
                properties: { ProducerName: 'Current farm boundary', FeatureType: 'Polygon' },
                geometry: { type: 'Polygon', coordinates: [ring] }
            }]
        };
    }

    function currentBoundary() {
        const features = typeof currentGeoJSON !== 'undefined' && currentGeoJSON.features;
        if (!Array.isArray(features) || features.length !== 1) {
            throw new Error('Keep exactly one farm polygon in this review.');
        }
        const geometry = features[0] && features[0].geometry;
        if (!geometry || geometry.type !== 'Polygon' || !Array.isArray(geometry.coordinates) ||
            geometry.coordinates.length !== 1) {
            throw new Error('The farm boundary must be one Polygon without holes.');
        }
        const ring = closedRing(geometry.coordinates[0]);
        if (!ring) throw new Error('The farm boundary needs at least three valid corners.');
        return ring;
    }

    function issueMessages(results) {
        const issues = [];
        const groups = results && results.issues ? results.issues : {};
        Object.keys(groups).forEach(function (name) {
            const group = groups[name];
            if (!group) return;
            const items = [
                group.invalidFeatures,
                group.selfIntersectingFeatures,
                group.featuresWithSharpAngles,
                group.featuresWithHoles
            ].filter(Array.isArray).flat();
            items.forEach(function (item) {
                issues.push(item.reason || item.message || name);
            });
        });
        return [...new Set(issues)];
    }

    async function runChecks() {
        const boundary = currentBoundary();
        if (typeof runValidationPipeline !== 'function') {
            throw new Error('GeoRoots validation is not ready yet.');
        }
        const results = await runValidationPipeline(mobileFeatureCollection(boundary), {
            stages: ['geometricValidity', 'duplicateVertices', 'selfIntersections', 'holes', 'slivers'],
            fix: false
        });
        const issues = issueMessages(results);
        const report = { type: 'validation', valid: issues.length === 0, issues: issues };
        send(report);
        return report;
    }

    function addMobileActions() {
        const actions = document.createElement('div');
        actions.id = 'copra-farm-editor-actions';
        actions.style.cssText = [
            'position:fixed', 'right:16px', 'bottom:20px', 'z-index:10000',
            'display:flex', 'gap:8px', 'max-width:calc(100vw - 32px)'
        ].join(';');

        const check = document.createElement('button');
        check.type = 'button';
        check.textContent = 'Check boundary';
        check.style.cssText = 'border:1px solid #0b7a3d;border-radius:12px;padding:12px 14px;background:#fff;color:#0b7a3d;font-weight:700;';
        check.addEventListener('click', async function () {
            try {
                const report = await runChecks();
                if (typeof showErrorNotification === 'function') {
                    showErrorNotification(
                        report.valid ? 'Boundary check passed.' : 'Review the reported boundary issues.',
                        report.valid ? 'green' : 'amber'
                    );
                }
            } catch (error) {
                send({ type: 'validation', valid: false, issues: [error.message || 'Unable to check the boundary.'] });
            }
        });

        const apply = document.createElement('button');
        apply.type = 'button';
        apply.textContent = 'Apply boundary';
        apply.style.cssText = 'border:0;border-radius:12px;padding:12px 14px;background:#0b7a3d;color:#fff;font-weight:700;';
        apply.addEventListener('click', async function () {
            try {
                const report = await runChecks();
                if (!report.valid) return;
                send({ type: 'apply', coordinates: currentBoundary() });
            } catch (error) {
                send({ type: 'validation', valid: false, issues: [error.message || 'Unable to apply the boundary.'] });
            }
        });
        actions.append(check, apply);
        document.body.appendChild(actions);
    }

    window.CopraFarmBoundaryEditor = {
        loadExisting: function (coordinates) {
            const featureCollection = mobileFeatureCollection(coordinates);
            if (typeof hideWelcomeOverlay === 'function') hideWelcomeOverlay();
            if (!map && typeof initializeMap === 'function') initializeMap();
            if (typeof processGeoJSON !== 'function') {
                throw new Error('GeoRoots Editor is not ready yet.');
            }
            processGeoJSON(featureCollection);
            setTimeout(function () {
                try {
                    const bounds = L.polygon(featureCollection.features[0].geometry.coordinates[0]
                        .map(function (point) { return [point[1], point[0]]; })).getBounds();
                    if (map) map.fitBounds(bounds, { padding: [24, 24] });
                } catch (_) {}
            }, 100);
        },
        check: runChecks
    };

    addMobileActions();
})();
