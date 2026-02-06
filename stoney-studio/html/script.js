// Hide UI initially — will be shown when we receive an 'open' message from the client
const desktop = document.getElementById('desktop');
const studioWindow = document.getElementById('studioWindow');
const cdPlayerWindow = document.getElementById('cdPlayerWindow');
const labelWindow = document.getElementById('labelWindow');
const registerWindow = document.getElementById('registerWindow');
const studioIcon = document.getElementById('studioIcon');
const newsWindow = document.getElementById('newsWindow');

const newsList = document.getElementById('newsList');
const newsTabs = document.getElementById('newsTabs');

const labelInfo = document.getElementById('labelInfo');
const signArtistIdInput = document.getElementById('signArtistId');

const studioHeaderBar = document.getElementById('studioHeaderBar');
const artistNameDisplay = document.getElementById('artistNameDisplay');
const artistTierDisplay = document.getElementById('artistTierDisplay');

const studioMainView = document.getElementById('studioMainView');
const mySongsView = document.getElementById('mySongsView');
const mySongsList = document.getElementById('mySongsList');
const mySongsBackBtn = document.getElementById('mySongsBackBtn');
const allSalesView = document.getElementById('allSalesView');
const allSalesList = document.getElementById('allSalesList');
const allSalesBackBtn = document.getElementById('allSalesBackBtn');

let currentArtistName = null;
let currentArtistTier = null;

let activeNewsTab = 'monthlyRanks';
let lastNewsData = null;

// CD player (YouTube Iframe API) so we can control volume
let cdYtReady = false;
let cdYtPlayer = null;
let cdPendingVideoId = null;
const CD_DEFAULT_YT_VOLUME = 100;

window.onYouTubeIframeAPIReady = function () {
    cdYtReady = true;
    try {
        cdYtPlayer = new YT.Player('youtubePlayer', {
            width: '560',
            height: '315',
            videoId: '',
            playerVars: {
                autoplay: 1,
                controls: 1,
                disablekb: 0,
                fs: 1,
                modestbranding: 1,
                rel: 0,
                playsinline: 1,
            },
            events: {
                onReady: () => {
                    try { cdYtPlayer.setVolume(CD_DEFAULT_YT_VOLUME); } catch (_) {}
                    if (cdPendingVideoId) {
                        try {
                            cdYtPlayer.loadVideoById({ videoId: cdPendingVideoId });
                            cdYtPlayer.playVideo();
                        } catch (_) {}
                        cdPendingVideoId = null;
                    }
                },
            },
        });
    } catch (_) {
        cdYtPlayer = null;
    }
};

desktop.style.display = 'none';

const getResNameSafe = () => {
    try {
        if (typeof GetParentResourceName === 'function') {
            return GetParentResourceName();
        }
    } catch (_) {}
    return null;
};

const postSafe = (endpoint, payload) => {
    const res = getResNameSafe();
    if (!res) return Promise.resolve();
    return fetch(`https://${res}/${endpoint}`, {
        method: 'POST',
        headers: payload ? { 'Content-Type': 'application/json' } : undefined,
        body: payload ? JSON.stringify(payload) : undefined,
    }).catch(() => {});
};

window.addEventListener('error', (e) => {
    const msg = (e && (e.message || (e.error && e.error.message))) || 'JS error';
    const src = (e && e.filename) || '';
    const line = (e && e.lineno) || '';
    postSafe('nuiError', { message: String(msg), source: String(src), line: String(line) });
});

// Tell Lua that the NUI is loaded and ready to receive open messages.
postSafe('nuiReady');

const notifyShown = () => {
    postSafe('uiShown');
};

const notifyClosed = () => {
    postSafe('uiClosed');
};

window.addEventListener('message', (event) => {
    const data = event.data;
    if (data.action === 'open') {
        desktop.style.display = 'block';
        studioWindow.style.display = 'block';
        cdPlayerWindow.style.display = 'none';
        labelWindow.style.display = 'none';
        newsWindow.style.display = 'none';
        registerWindow.style.display = 'none';

        if (typeof data.artistName === 'string' && data.artistName.length) {
            currentArtistName = data.artistName;
            artistNameDisplay.textContent = currentArtistName;
            studioHeaderBar.style.display = 'flex';
            if (typeof data.artistTier === 'string' && data.artistTier.length) {
                currentArtistTier = data.artistTier;
                artistTierDisplay.textContent = currentArtistTier;
            } else {
                currentArtistTier = null;
                artistTierDisplay.textContent = '—';
            }
        } else {
            currentArtistName = null;
            artistNameDisplay.textContent = '—';
            studioHeaderBar.style.display = 'none';
            currentArtistTier = null;
            artistTierDisplay.textContent = '—';
        }

        if (data.needsRegistration) {
            desktop.style.display = 'none';
            studioWindow.style.display = 'none';
            labelWindow.style.display = 'none';
            cdPlayerWindow.style.display = 'none';
            registerWindow.style.display = 'block';
        }

        // Always default to main view when opening.
        if (studioMainView) studioMainView.classList.add('active');
        if (mySongsView) mySongsView.classList.remove('active');
        if (allSalesView) allSalesView.classList.remove('active');

        notifyShown();
    } else if (data.action === 'openLabel') {
        desktop.style.display = 'block';
        studioWindow.style.display = 'none';
        cdPlayerWindow.style.display = 'none';
        labelWindow.style.display = 'block';
        newsWindow.style.display = 'none';
        registerWindow.style.display = 'none';

        refreshLabelInfo();
        notifyShown();
    } else if (data.action === 'openNews') {
        desktop.style.display = 'block';
        studioWindow.style.display = 'none';
        cdPlayerWindow.style.display = 'none';
        labelWindow.style.display = 'none';
        newsWindow.style.display = 'block';
        registerWindow.style.display = 'none';
        refreshNews();
        notifyShown();
    } else if (data.action === 'close') {
        desktop.style.display = 'none';
        studioWindow.style.display = 'none';
        cdPlayerWindow.style.display = 'none';
        labelWindow.style.display = 'none';
        newsWindow.style.display = 'none';
        registerWindow.style.display = 'none';
        notifyClosed();
    } else if (data.action === 'playCD') {
        const link = data.link;
        const videoId = getYouTubeVideoId(link);
        if (videoId) {
            desktop.style.display = 'block';
            cdPlayerWindow.style.display = 'block';
            if (cdYtReady && cdYtPlayer && typeof cdYtPlayer.loadVideoById === 'function') {
                try {
                    try { cdYtPlayer.setVolume(CD_DEFAULT_YT_VOLUME); } catch (_) {}
                    cdYtPlayer.loadVideoById({ videoId });
                    cdYtPlayer.playVideo();
                } catch (_) {
                    cdPendingVideoId = videoId;
                }
            } else {
                cdPendingVideoId = videoId;
            }
            notifyShown();
        }
    }
});

const showMainView = () => {
    if (studioMainView) studioMainView.classList.add('active');
    if (mySongsView) mySongsView.classList.remove('active');
    if (allSalesView) allSalesView.classList.remove('active');
};

const showMySongsView = () => {
    if (studioMainView) studioMainView.classList.remove('active');
    if (mySongsView) mySongsView.classList.add('active');
    if (allSalesView) allSalesView.classList.remove('active');
};

const showAllSalesView = () => {
    if (studioMainView) studioMainView.classList.remove('active');
    if (mySongsView) mySongsView.classList.remove('active');
    if (allSalesView) allSalesView.classList.add('active');
};

if (mySongsBackBtn) {
    mySongsBackBtn.addEventListener('click', () => {
        showMainView();
    });
}

if (allSalesBackBtn) {
    allSalesBackBtn.addEventListener('click', () => {
        showMainView();
    });
}

const refreshLabelInfo = () => {
    if (!labelInfo) return;
    labelInfo.innerHTML = '<div class="sales-summary">Loading label...</div>';

    fetch(`https://${GetParentResourceName()}/getLabel`, { method: 'POST' })
        .then(r => r.json())
        .then((data) => {
            if (!data || data.ok === false) {
                labelInfo.innerHTML = `<div class="sales-summary">${escapeHtml((data && data.message) ? data.message : 'Could not load label')}</div>`;
                return;
            }

            const labelName = (data && data.label && data.label.name) ? data.label.name : '';
            const labelIcon = (data && data.label && data.label.icon) ? data.label.icon : '';
            const artists = (data && data.artists) ? data.artists : [];

            let html = '<h3>Label</h3>';
            html += `<div class="sales-summary"><strong>Name:</strong> ${escapeHtml(labelName || '—')} &nbsp; | &nbsp; <strong>Signed Artists:</strong> ${artists.length}</div>`;
            if (labelIcon) {
                html += `<div class="sales-summary"><img src="${escapeHtml(labelIcon)}" alt="Label Icon" style="width:32px;height:32px;vertical-align:middle;border-radius:6px;"> &nbsp; Icon Preview</div>`;
            }

            html += '<h3>Roster</h3>';
            if (!artists.length) {
                html += '<div class="sales-summary">No artists signed yet. Enter an online Server ID to sign them.</div>';
            } else {
                for (const a of artists) {
                    const owner = a.owner || '';
                    const name = a.artist_name || 'Unknown';
                    html += `<div class="sales-row"><div class="sales-title">${escapeHtml(name)}</div><div class="sales-meta"><button class="releaseArtistBtn" data-owner="${escapeHtml(owner)}">Release</button></div></div>`;
                }
            }

            labelInfo.innerHTML = html;

            for (const btn of document.querySelectorAll('.releaseArtistBtn')) {
                btn.addEventListener('click', () => {
                    const owner = btn.getAttribute('data-owner') || '';
                    if (!owner) return;
                    fetch(`https://${GetParentResourceName()}/releaseArtist`, {
                        method: 'POST',
                        headers: { 'Content-Type': 'application/json' },
                        body: JSON.stringify({ owner })
                    })
                        .then(r => r.json())
                        .then(() => refreshLabelInfo())
                        .catch(() => refreshLabelInfo());
                });
            }
        })
        .catch(() => {
            labelInfo.innerHTML = '<div class="sales-summary">Could not load label (NUI error)</div>';
        });
};

const closeUI = () => {
    desktop.style.display = 'none';
    studioWindow.style.display = 'none';
    cdPlayerWindow.style.display = 'none';
    labelWindow.style.display = 'none';
    newsWindow.style.display = 'none';
    registerWindow.style.display = 'none';
    postSafe('closeUI')
        .catch(() => postSafe('close'));
};

window.addEventListener('keydown', (e) => {
    if (e && (e.key === 'Escape' || e.key === 'Esc')) {
        closeUI();
    }
});

const setActiveNewsTab = (tabKey) => {
    activeNewsTab = tabKey || 'monthlyRanks';
    if (newsTabs) {
        for (const btn of newsTabs.querySelectorAll('.tab-btn')) {
            const key = btn.getAttribute('data-tab');
            btn.classList.toggle('active', key === activeNewsTab);
        }
    }
    renderNewsTab();
};

const bindMonthlyPlaqueButtons = () => {
    for (const btn of document.querySelectorAll('.claimMonthlyPlaqueBtn')) {
        btn.addEventListener('click', () => {
            const title = btn.getAttribute('data-title') || '';
            if (!title) return;
            fetch(`https://${GetParentResourceName()}/claimMonthlyPlaque`, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ title })
            })
                .then(r => r.json())
                .then((res) => {
                    refreshNews();
                })
                .catch(() => refreshNews());
        });
    }
};

const bindYearlyAwardButtons = () => {
    for (const btn of document.querySelectorAll('.claimYearlyAwardBtn')) {
        btn.addEventListener('click', () => {
            const title = btn.getAttribute('data-title') || '';
            if (!title) return;
            fetch(`https://${GetParentResourceName()}/claimYearlyAward`, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ title })
            })
                .then(r => r.json())
                .then((res) => {
                    refreshNews();
                })
                .catch(() => refreshNews());
        });
    }
};

const renderNewsTab = () => {
    if (!newsList) return;
    if (!lastNewsData || lastNewsData.ok === false) {
        newsList.innerHTML = '<div class="sales-summary">Press Refresh News to load charts.</div>';
        return;
    }

    const data = lastNewsData;
    const month = data.month || '—';
    const top = data.top || [];
    const myAwards = data.myAwards || [];
    const year = data.year || '—';
    const yearTop = data.yearTop || null;
    const yearTopList = data.yearTopList || [];
    const myYearlyAward = data.myYearlyAward || null;

    let html = '';

    if (activeNewsTab === 'monthlyRanks') {
        html += `<h3>Monthly Ranks</h3>`;
        html += `<div class="sales-summary"><strong>Month:</strong> ${escapeHtml(month)} &nbsp; | &nbsp; <strong>Top songs:</strong> ${top.length}</div>`;

        if (!top.length) {
            html += '<div class="sales-summary">No sales recorded yet this month.</div>';
        } else {
            for (const row of top) {
                const rank = row.rank || '?';
                const title = row.title || 'Unknown';
                const sales = row.sales || 0;
                const artist = row.artistName || 'Unknown';
                const tier = row.artistTier || '—';
                html += `<div class="sales-row"><div class="sales-title">#${escapeHtml(rank)} ${escapeHtml(title)} — ${escapeHtml(artist)}</div><div class="sales-meta">${escapeHtml(sales)} sold • ${escapeHtml(tier)}</div></div>`;
            }
        }
    } else if (activeNewsTab === 'monthlyAwards') {
        html += `<h3>Monthly Awards</h3>`;
        html += `<div class="sales-summary"><strong>Month:</strong> ${escapeHtml(month)}</div>`;

        const unclaimed = (myAwards || []).filter(a => parseInt(a.claimed, 10) !== 1);
        if (!unclaimed.length) {
            html += '<div class="sales-summary">No monthly plaque awards available to claim.</div>';
        } else {
            for (const a of unclaimed) {
                const t = a.title || 'Unknown';
                const tier = a.tier || '—';
                const sales = a.sales || 0;
                const rank = a.rank || '?';
                html += `<div class="sales-row"><div class="sales-title">${escapeHtml(t)}</div><div class="sales-meta">#${escapeHtml(rank)} • ${escapeHtml(sales)} sold • ${escapeHtml(tier)} <button class="claimMonthlyPlaqueBtn" data-title="${escapeHtml(t)}">Claim</button></div></div>`;
            }
        }
    } else if (activeNewsTab === 'yearlyRanks') {
        html += `<h3>Yearly Ranks</h3>`;
        html += `<div class="sales-summary"><strong>Year:</strong> ${escapeHtml(year)} &nbsp; | &nbsp; <strong>Top songs:</strong> ${yearTopList.length}</div>`;

        if (!yearTopList.length) {
            html += '<div class="sales-summary">No sales recorded yet this year.</div>';
        } else {
            for (const row of yearTopList) {
                const rank = row.rank || '?';
                const title = row.title || 'Unknown';
                const sales = row.sales || 0;
                const artist = row.artistName || 'Unknown';
                const tier = row.artistTier || '—';
                html += `<div class="sales-row"><div class="sales-title">#${escapeHtml(rank)} ${escapeHtml(title)} — ${escapeHtml(artist)}</div><div class="sales-meta">${escapeHtml(sales)} sold • ${escapeHtml(tier)}</div></div>`;
            }
        }
    } else if (activeNewsTab === 'yearlyAwards') {
        html += `<h3>Yearly Awards</h3>`;
        html += `<div class="sales-summary"><strong>Year:</strong> ${escapeHtml(year)}</div>`;

        if (yearTop && yearTop.title) {
            html += `<div class="sales-row"><div class="sales-title">#1 Song of the Year: ${escapeHtml(yearTop.title)} — ${escapeHtml(yearTop.artistName || 'Unknown')}</div><div class="sales-meta">${escapeHtml(yearTop.sales || 0)} sold • ${escapeHtml(yearTop.artistTier || '—')}</div></div>`;
        } else {
            html += '<div class="sales-summary">No Song of the Year yet (not enough sales).</div>';
        }

        if (myYearlyAward && myYearlyAward.title && parseInt(myYearlyAward.claimed, 10) !== 1) {
            html += `<div class="sales-row"><div class="sales-title">My Song of the Year Trophy</div><div class="sales-meta">${escapeHtml(myYearlyAward.title)} • ${escapeHtml(myYearlyAward.sales || 0)} sold <button class="claimYearlyAwardBtn" data-title="${escapeHtml(myYearlyAward.title)}">Claim Trophy</button></div></div>`;
        }
    } else if (activeNewsTab === 'reviews') {
        const reviews = data.reviews || [];
        html += `<h3>Customer Reviews</h3>`;
        html += `<div class="sales-summary">Recent customer thoughts on your songs.</div>`;

        if (!reviews.length) {
            html += '<div class="sales-summary">No reviews yet. Sell more CDs to generate reviews.</div>';
        } else {
            for (const r of reviews) {
                const title = r.title || 'Unknown';
                const who = r.reviewer || 'Customer';
                const rating = parseInt(r.rating || 0, 10) || 0;
                const text = r.text || '';
                const stars = rating > 0 ? ('★'.repeat(Math.min(5, Math.max(1, rating)))) : '';
                html += `<div class="sales-row"><div class="sales-title">${escapeHtml(title)} — ${escapeHtml(who)}</div><div class="sales-meta">${escapeHtml(stars)} ${escapeHtml(text)}</div></div>`;
            }
        }
    }

    newsList.innerHTML = html;
    bindMonthlyPlaqueButtons();
    bindYearlyAwardButtons();
};

const refreshNews = () => {
    if (!newsList) return;
    newsList.innerHTML = '<div class="sales-summary">Loading news...</div>';
    const endpoint = (activeNewsTab === 'reviews') ? 'getReviews' : 'getMonthlyNews';
    fetch(`https://${GetParentResourceName()}/${endpoint}`, { method: 'POST' })
        .then(r => r.json())
        .then((data) => {
            if (!data || data.ok === false) {
                lastNewsData = data || { ok: false };
                newsList.innerHTML = `<div class="sales-summary">${escapeHtml((data && data.message) ? data.message : 'Could not load news')}</div>`;
                return;
            }

            lastNewsData = data;
            renderNewsTab();
        })
        .catch(() => {
            newsList.innerHTML = '<div class="sales-summary">Could not load news (NUI error)</div>';
        });
};

function getYouTubeVideoId(url) {
    const regExp = /^.*(youtu.be\/|v\/|u\/\w\/|embed\/|watch\?v=|&v=)([^#&?]*).*/;
    const match = url.match(regExp);
    return (match && match[2].length == 11) ? match[2] : null;
}

studioIcon.onclick = () => {
    studioWindow.style.display = 'block';
};

document.getElementById('minimizeBtn').onclick = () => {
    studioWindow.style.display = 'none';
};

document.getElementById('closeBtn').onclick = () => closeUI();
document.getElementById('registerCloseBtn').onclick = () => closeUI();

document.getElementById('cdMinimizeBtn').onclick = () => {
    cdPlayerWindow.style.display = 'none';
    postSafe('cdUnfocus');
};

document.getElementById('cdCloseBtn').onclick = () => {
    cdPlayerWindow.style.display = 'none';
    cdPendingVideoId = null;
    if (cdYtPlayer && typeof cdYtPlayer.stopVideo === 'function') {
        try { cdYtPlayer.stopVideo(); } catch (_) {}
    }
    postSafe('cdStopped');
};

document.getElementById('hideBtn').onclick = () => {
    cdPlayerWindow.style.display = 'none';
    postSafe('cdUnfocus');
};

document.getElementById('playBtn').onclick = () => {
    if (cdYtPlayer && typeof cdYtPlayer.playVideo === 'function') {
        try {
            try { cdYtPlayer.setVolume(CD_DEFAULT_YT_VOLUME); } catch (_) {}
            cdYtPlayer.playVideo();
        } catch (_) {}
    }
};

document.getElementById('labelMinimizeBtn').onclick = () => {
    labelWindow.style.display = 'none';
};

document.getElementById('labelCloseBtn').onclick = () => closeUI();

document.getElementById('newsMinimizeBtn').onclick = () => {
    newsWindow.style.display = 'none';
};

document.getElementById('newsCloseBtn').onclick = () => closeUI();

document.getElementById('refreshNewsBtn').onclick = () => refreshNews();

if (newsTabs) {
    newsTabs.addEventListener('click', (e) => {
        const btn = e.target && e.target.closest ? e.target.closest('.tab-btn') : null;
        if (!btn) return;
        const tab = btn.getAttribute('data-tab') || 'monthlyRanks';
        setActiveNewsTab(tab);
        // If switching to reviews, fetch the right data.
        if (tab === 'reviews') {
            refreshNews();
        }
    });
}

setActiveNewsTab(activeNewsTab);

document.getElementById('purchaseLabelBtn').onclick = () => {
    fetch(`https://${GetParentResourceName()}/purchaseLabel`, {
        method: 'POST'
    }).then(() => {
        refreshLabelInfo();
    }).catch(err => console.error('purchaseLabel error', err));
};

document.getElementById('setLabelNameBtn').onclick = () => {
    const name = document.getElementById('labelName').value.trim();
    if (!name) {
        alert('Please enter a label name');
        return;
    }
    fetch(`https://${GetParentResourceName()}/setLabelName`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ name })
    }).then(() => {
        refreshLabelInfo();
    }).catch(err => console.error('setLabelName error', err));
};

document.getElementById('setLabelIconBtn').onclick = () => {
    const icon = document.getElementById('labelIcon').value.trim();
    if (!icon) {
        alert('Please enter an icon URL');
        return;
    }
    fetch(`https://${GetParentResourceName()}/setLabelIcon`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ icon })
    }).then(() => {
        refreshLabelInfo();
    }).catch(err => console.error('setLabelIcon error', err));
};

document.getElementById('signArtistBtn').onclick = () => {
    const serverId = (signArtistIdInput && signArtistIdInput.value) ? signArtistIdInput.value.trim() : '';
    if (!serverId) {
        alert('Enter an online Server ID');
        return;
    }
    fetch(`https://${GetParentResourceName()}/signArtist`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ serverId })
    })
        .then(r => r.json())
        .then((res) => {
            if (res && res.ok === false) {
                alert(res.message || 'Could not sign artist');
            } else {
                if (signArtistIdInput) signArtistIdInput.value = '';
            }
            refreshLabelInfo();
        })
        .catch(() => refreshLabelInfo());
};

const cdAmountInput = document.getElementById('cdAmount');
if (cdAmountInput) {
    cdAmountInput.addEventListener('input', () => {
        const raw = parseInt(cdAmountInput.value, 10);
        if (!Number.isFinite(raw)) return;
        let v = raw;
        if (v < 10) v = 10;
        if (v > 100) v = 100;
        if (v !== raw) cdAmountInput.value = String(v);
    });
}

document.getElementById('burnBtn').onclick = () => {
    const title = document.getElementById('songTitle').value.trim();
    const songLink = document.getElementById('songLink').value.trim();
    const artwork = document.getElementById('artworkLink').value.trim();
    const amountInput = document.getElementById('cdAmount');
    const amount = parseInt(amountInput.value, 10);

    if (!Number.isFinite(amount) || amount < 10 || amount > 100) {
        alert('CD amount must be between 10 and 100');
        if (amountInput) {
            amountInput.value = String(Math.min(100, Math.max(10, Number.isFinite(amount) ? amount : 10)));
            amountInput.focus();
        }
        return;
    }

    if (!title) {
        alert('Please enter a song title');
        document.getElementById('songTitle').focus();
        return;
    }

    if (!songLink) {
        alert('Please enter a YouTube link');
        document.getElementById('songLink').focus();
        return;
    }

    fetch(`https://${GetParentResourceName()}/burnCD`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ title, songLink, artwork, amount })
    })
        .then(() => {
            // Keep the studio window open so the user can close it or burn more.
        })
        .catch(err => console.error('burnCD error', err));
}

document.getElementById('sellBtn').onclick = () => {
    fetch(`https://${GetParentResourceName()}/sellCDs`, {
        method: 'POST'
    }).then(() => {
        // Optionally give feedback
    }).catch(err => console.error('sellCDs error', err));
}

document.getElementById('checkBtn').onclick = () => {
    fetch(`https://${GetParentResourceName()}/getPopularity`, {
        method: 'POST'
    }).then(response => response.json()).then(data => {
        const payload = (data && data.songSales) ? data : { songSales: data };
        const songSales = payload.songSales || {};

        if (typeof payload.artistName === 'string' && payload.artistName.length) {
            currentArtistName = payload.artistName;
            artistNameDisplay.textContent = currentArtistName;
            studioHeaderBar.style.display = 'flex';
        }

        if (typeof payload.artistTier === 'string' && payload.artistTier.length) {
            currentArtistTier = payload.artistTier;
            artistTierDisplay.textContent = currentArtistTier;
        }

        const totalSold = Object.values(songSales).reduce((sum, v) => sum + (parseInt(v, 10) || 0), 0);

        let html = '<h3>Popularity</h3>';
        html += `<div class="sales-summary"><strong>Artist:</strong> ${currentArtistName || '—'} &nbsp; | &nbsp; <strong>Tier:</strong> ${currentArtistTier || '—'} &nbsp; | &nbsp; <strong>Total CDs sold:</strong> ${totalSold}</div>`;

        const entries = Object.entries(songSales);
        if (!entries.length) {
            html += '<div class="sales-summary">No sales recorded yet.</div>';
        } else {
            for (const [title, sales] of entries) {
                const price = Math.min(150, 25 + Math.floor((parseInt(sales, 10) || 0) / 10) * 10);
                html += `<div class="sales-row"><div class="sales-title">${escapeHtml(title)}</div><div class="sales-meta">${sales} sold • $${price}/CD</div></div>`;
            }
        }

        document.getElementById('popularityList').innerHTML = html;
    }).catch(err => console.error('getPopularity error', err));
}

const fmtMoney = (value) => {
    const n = Number.isFinite(value) ? value : (parseInt(value, 10) || 0);
    return `$${n}`;
};

document.getElementById('allSalesBtn').onclick = () => {
    if (!allSalesList) return;
    allSalesList.innerHTML = '<div class="sales-summary">Loading sales...</div>';

    fetch(`https://${GetParentResourceName()}/getAllSales`, {
        method: 'POST'
    })
        .then(r => r.json())
        .then((data) => {
            const rows = (data && data.sales) ? data.sales : [];

            let totalCdUnits = 0;
            let totalDigitalUnits = 0;
            let totalCdRevenue = 0;
            let totalDigitalRevenue = 0;
            let totalUnclaimed = 0;

            for (const row of rows) {
                totalCdUnits += parseInt(row.cd_units, 10) || 0;
                totalDigitalUnits += parseInt(row.digital_units, 10) || 0;
                totalCdRevenue += parseInt(row.cd_revenue, 10) || 0;
                totalDigitalRevenue += parseInt(row.digital_revenue, 10) || 0;
                totalUnclaimed += parseInt(row.unclaimed_digital, 10) || 0;
            }

            let html = '<h3>All Sales</h3>';
            html += `<div class="sales-summary"><strong>CD Units:</strong> ${totalCdUnits} &nbsp; | &nbsp; <strong>Online Units:</strong> ${totalDigitalUnits} &nbsp; | &nbsp; <strong>Total Revenue:</strong> ${fmtMoney(totalCdRevenue + totalDigitalRevenue)} &nbsp; | &nbsp; <strong>Unclaimed Online:</strong> ${fmtMoney(totalUnclaimed)}</div>`;

            if (!rows.length) {
                html += '<div class="sales-summary">No songs found yet.</div>';
                allSalesList.innerHTML = html;
                showAllSalesView();
                return;
            }

            for (const row of rows) {
                const title = row.title || 'Unknown';
                const cdUnits = parseInt(row.cd_units, 10) || 0;
                const digitalUnits = parseInt(row.digital_units, 10) || 0;
                const cdRevenue = parseInt(row.cd_revenue, 10) || 0;
                const digitalRevenue = parseInt(row.digital_revenue, 10) || 0;
                const totalRevenue = parseInt(row.total_revenue, 10) || (cdRevenue + digitalRevenue);
                const unclaimed = parseInt(row.unclaimed_digital, 10) || 0;

                const unclaimedLabel = unclaimed > 0 ? ` • Unclaimed: ${fmtMoney(unclaimed)}` : '';
                html += `<div class="sales-row"><div class="sales-title">${escapeHtml(title)}</div><div class="sales-meta">CDs: ${cdUnits} (${fmtMoney(cdRevenue)}) • Online: ${digitalUnits} (${fmtMoney(digitalRevenue)}) • Total: ${fmtMoney(totalRevenue)}${unclaimedLabel}</div></div>`;
            }

            allSalesList.innerHTML = html;
            showAllSalesView();
        })
        .catch(err => console.error('getAllSales error', err));
};

document.getElementById('mySongsBtn').onclick = () => {
    fetch(`https://${GetParentResourceName()}/getSongs`, {
        method: 'POST'
    })
        .then(r => r.json())
        .then((data) => {
            const songs = (data && data.songs) ? data.songs : [];
            const songSales = (data && data.songSales) ? data.songSales : {};

            if (typeof data.artistName === 'string' && data.artistName.length) {
                currentArtistName = data.artistName;
                artistNameDisplay.textContent = currentArtistName;
                studioHeaderBar.style.display = 'flex';
            }

            if (typeof data.artistTier === 'string' && data.artistTier.length) {
                currentArtistTier = data.artistTier;
                artistTierDisplay.textContent = currentArtistTier;
            }

            if (mySongsList) {
                let html = `<div class="sales-summary"><strong>Artist:</strong> ${currentArtistName || '—'} &nbsp; | &nbsp; <strong>Tier:</strong> ${currentArtistTier || '—'} &nbsp; | &nbsp; Click a song to load it into the burner.</div>`;

                if (!songs.length) {
                    html += '<div class="sales-summary">No songs saved yet. Burn a CD once and it will show up here.</div>';
                    mySongsList.innerHTML = html;
                    showMySongsView();
                    return;
                }

                for (const song of songs) {
                    const title = song.title || 'Unknown';
                    const sales = songSales[title] || 0;
                    html += `<div class="sales-row song-row" data-title="${escapeHtml(title)}" data-link="${escapeHtml(song.link || '')}" data-artwork="${escapeHtml(song.artwork || '')}">
                        <div class="sales-title">${escapeHtml(title)}</div>
                        <div class="sales-meta">${sales} sold</div>
                    </div>`;
                }

                mySongsList.innerHTML = html;
                showMySongsView();
            }

            for (const el of document.querySelectorAll('.song-row')) {
                el.addEventListener('click', () => {
                    const title = el.getAttribute('data-title') || '';
                    const link = el.getAttribute('data-link') || '';
                    const artwork = el.getAttribute('data-artwork') || '';

                    document.getElementById('songTitle').value = title;
                    document.getElementById('songLink').value = link;
                    document.getElementById('artworkLink').value = artwork;
                    document.getElementById('cdAmount').focus();
                    showMainView();
                });
            }
        })
        .catch(err => console.error('getSongs error', err));
};

function escapeHtml(unsafe) {
    if (unsafe == null) return '';
    return String(unsafe)
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#039;');
}

document.getElementById('registerArtistBtn').onclick = () => {
    const input = document.getElementById('artistNameInput');
    const status = document.getElementById('registerStatus');
    const name = (input.value || '').trim();

    status.textContent = '';
    if (!name) {
        status.textContent = 'Enter an artist name.';
        input.focus();
        return;
    }

    fetch(`https://${GetParentResourceName()}/registerArtist`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ name })
    })
        .then(r => r.json())
        .then((res) => {
            if (res && res.ok) {
                currentArtistName = res.artistName || name;
                artistNameDisplay.textContent = currentArtistName;
                studioHeaderBar.style.display = 'flex';
                status.textContent = 'Registered! Welcome to the industry.';
                registerWindow.style.display = 'none';
                desktop.style.display = 'block';
            } else {
                status.textContent = (res && res.message) ? res.message : 'Could not register.';
            }
        })
        .catch(() => {
            status.textContent = 'Registration failed (NUI error).';
        });
};

document.getElementById('convertBtn').onclick = () => {
    const title = document.getElementById('songTitle').value.trim();
    if (title) {
        fetch(`https://${GetParentResourceName()}/convertToVinyl`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ title })
        })
            .then(r => r.json())
            .then((res) => {
                if (res && res.ok) {
                    alert(res.message || 'Converted CD to Vinyl!');
                } else {
                    alert((res && res.message) ? res.message : 'Conversion failed');
                }
            })
            .catch(err => console.error('convertToVinyl error', err));
    } else {
        alert('Enter song title to convert');
    }
}

document.getElementById('purchaseLabelBtn').onclick = () => {
    fetch(`https://${GetParentResourceName()}/purchaseLabel`, { method: 'POST' })
        .then(() => refreshLabelInfo())
        .catch(err => console.error('purchaseLabel error', err));
};

document.getElementById('setLabelNameBtn').onclick = () => {
    const name = document.getElementById('labelName').value.trim();
    if (name) {
        fetch(`https://${GetParentResourceName()}/setLabelName`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ name })
        })
            .then(() => refreshLabelInfo())
            .catch(err => console.error('setLabelName error', err));
    } else {
        alert('Enter label name');
    }
};

document.getElementById('setLabelIconBtn').onclick = () => {
    const icon = document.getElementById('labelIcon').value.trim();
    if (icon) {
        fetch(`https://${GetParentResourceName()}/setLabelIcon`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ icon })
        })
            .then(() => refreshLabelInfo())
            .catch(err => console.error('setLabelIcon error', err));
    } else {
        alert('Enter icon URL');
    }
};

document.getElementById('labelMinimizeBtn').onclick = () => {
    labelWindow.style.display = 'none';
};

document.getElementById('labelCloseBtn').onclick = () => closeUI();

document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') {
        e.preventDefault();
        closeUI();
    }
});
