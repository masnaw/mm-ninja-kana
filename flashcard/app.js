(function () {
  'use strict';

  var STORAGE_PREFIX = 'mm_flashcard_known_v1_';
  var decks = [];
  var currentDeck = null;
  var sessionQueue = [];
  var currentCard = null;
  var knownIds = new Set();
  var isFlipped = false;
  var supportsSpeech = typeof window.speechSynthesis === 'object' && typeof window.SpeechSynthesisUtterance === 'function';

  var deckTabsEl = document.getElementById('deckTabs');
  var deckTitleEl = document.getElementById('deckTitle');
  var progressTextEl = document.getElementById('progressText');
  var progressFillEl = document.getElementById('progressFill');
  var progressBarEl = document.getElementById('progressBar');
  var queueTextEl = document.getElementById('queueText');
  var resetBtn = document.getElementById('resetBtn');
  var speechNoteEl = document.getElementById('speechNote');
  var stageEl = document.getElementById('cardStage');
  var doneCardEl = document.getElementById('doneCard');
  var doneSummaryEl = document.getElementById('doneSummary');
  var flashcardEl = document.getElementById('flashcard');
  var frontLabelEl = document.getElementById('frontLabel');
  var cardFrontTextEl = document.getElementById('cardFrontText');
  var cardHintEl = document.getElementById('cardHint');
  var cardRomajiEl = document.getElementById('cardRomaji');
  var cardMeaningEl = document.getElementById('cardMeaning');
  var cardExampleJpEl = document.getElementById('cardExampleJp');
  var cardExampleIdEl = document.getElementById('cardExampleId');
  var audioBtn = document.getElementById('audioBtn');
  var reviewBtn = document.getElementById('reviewBtn');
  var knownBtn = document.getElementById('knownBtn');
  var restartDeckBtn = document.getElementById('restartDeckBtn');

  function loadKnown(deckId) {
    try {
      var raw = localStorage.getItem(STORAGE_PREFIX + deckId);
      var parsed = raw ? JSON.parse(raw) : [];
      return new Set(Array.isArray(parsed) ? parsed : []);
    } catch (e) {
      return new Set();
    }
  }

  function saveKnown(deckId, set) {
    try {
      localStorage.setItem(STORAGE_PREFIX + deckId, JSON.stringify(Array.from(set)));
    } catch (e) {
      // Ignore storage quota / privacy mode errors.
    }
  }

  function renderTabs() {
    deckTabsEl.innerHTML = '';
    decks.forEach(function (deck) {
      var btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'deck-tab' + (currentDeck && currentDeck.id === deck.id ? ' is-active' : '');
      btn.textContent = deck.shortTitle || deck.title;
      btn.setAttribute('aria-pressed', currentDeck && currentDeck.id === deck.id ? 'true' : 'false');
      btn.addEventListener('click', function () {
        selectDeck(deck.id);
      });
      deckTabsEl.appendChild(btn);
    });
  }

  function updateStats() {
    if (!currentDeck) return;
    var total = currentDeck.cards.length;
    var knownCount = knownIds.size;
    var pct = total > 0 ? Math.round((knownCount / total) * 100) : 0;

    deckTitleEl.textContent = currentDeck.title;
    progressTextEl.textContent = knownCount + ' / ' + total + ' hafal';
    progressFillEl.style.width = pct + '%';
    progressBarEl.setAttribute('aria-valuenow', String(pct));
    queueTextEl.textContent = 'Tersisa sesi ini: ' + sessionQueue.length + ' kartu';
  }

  function setFlipped(next) {
    isFlipped = Boolean(next);
    flashcardEl.classList.toggle('is-flipped', isFlipped);
  }

  function showCard() {
    updateStats();
    if (!sessionQueue.length) {
      currentCard = null;
      stageEl.hidden = true;
      doneCardEl.hidden = false;
      doneSummaryEl.textContent = 'Semua ' + currentDeck.cards.length + ' kartu di dek "' + currentDeck.title + '" sudah ditandai hafal.';
      return;
    }

    stageEl.hidden = false;
    doneCardEl.hidden = true;
    currentCard = sessionQueue[0];
    setFlipped(false);

    var isWord = currentCard.front.length > 2;
    frontLabelEl.textContent = currentDeck.type === 'kana' ? 'AKSARA • KETUK UNTUK BALIK' : 'KOSAKATA • KETUK UNTUK BALIK';
    cardFrontTextEl.textContent = currentCard.front;
    cardFrontTextEl.classList.toggle('is-word', isWord);
    cardHintEl.textContent = currentCard.hint || '';
    cardRomajiEl.textContent = currentCard.romaji;
    cardMeaningEl.textContent = currentCard.meaning;
    cardExampleJpEl.textContent = currentCard.exampleJp || '';
    cardExampleIdEl.textContent = currentCard.exampleId || '';
  }

  function selectDeck(deckId) {
    var found = decks.find(function (d) { return d.id === deckId; });
    if (!found) return;
    currentDeck = found;
    knownIds = loadKnown(found.id);
    sessionQueue = found.cards.filter(function (c) { return !knownIds.has(c.id); });
    renderTabs();
    showCard();
  }

  function markKnown() {
    if (!currentCard || !currentDeck) return;
    knownIds.add(currentCard.id);
    saveKnown(currentDeck.id, knownIds);
    sessionQueue.shift();
    showCard();
  }

  function markReview() {
    if (!currentCard || !currentDeck) return;
    knownIds.delete(currentCard.id);
    saveKnown(currentDeck.id, knownIds);
    var card = sessionQueue.shift();
    // Re-insert a few positions ahead so the user practices it again in this session.
    var insertAt = Math.min(3, sessionQueue.length);
    sessionQueue.splice(insertAt, 0, card);
    showCard();
  }

  function speakCurrent() {
    if (!currentCard) return;
    if (!supportsSpeech) {
      speechNoteEl.hidden = false;
      speechNoteEl.textContent = 'Browser ini belum mendukung audio pelafalan otomatis (Web Speech API). Kamu tetap bisa membaca Romaji di balik kartu.';
      return;
    }

    try {
      window.speechSynthesis.cancel();
      var textToSpeak = currentCard.audioText || currentCard.front;
      var utter = new SpeechSynthesisUtterance(textToSpeak);
      utter.lang = 'ja-JP';
      utter.rate = 0.85;
      window.speechSynthesis.speak(utter);
      speechNoteEl.hidden = true;
    } catch (e) {
      speechNoteEl.hidden = false;
      speechNoteEl.textContent = 'Audio tidak dapat diputar saat ini. Coba ketuk tombol audio sekali lagi.';
    }
  }

  function resetCurrentDeck() {
    if (!currentDeck) return;
    knownIds = new Set();
    saveKnown(currentDeck.id, knownIds);
    sessionQueue = currentDeck.cards.slice();
    showCard();
  }

  flashcardEl.addEventListener('click', function () {
    setFlipped(!isFlipped);
  });
  audioBtn.addEventListener('click', speakCurrent);
  reviewBtn.addEventListener('click', markReview);
  knownBtn.addEventListener('click', markKnown);
  resetBtn.addEventListener('click', resetCurrentDeck);
  restartDeckBtn.addEventListener('click', resetCurrentDeck);

  document.addEventListener('keydown', function (event) {
    if (!currentCard) return;
    if (event.target && (event.target.tagName === 'INPUT' || event.target.tagName === 'TEXTAREA')) return;

    if (event.code === 'Space') {
      event.preventDefault();
      setFlipped(!isFlipped);
    } else if (event.key === 'a' || event.key === 'A') {
      speakCurrent();
    } else if (event.key === 'ArrowRight' || event.key === 'h' || event.key === 'H') {
      markKnown();
    } else if (event.key === 'ArrowLeft' || event.key === 'u' || event.key === 'U') {
      markReview();
    }
  });

  fetch('./data/decks.json')
    .then(function (res) {
      if (!res.ok) throw new Error('HTTP ' + res.status);
      return res.json();
    })
    .then(function (data) {
      decks = Array.isArray(data.decks) ? data.decks : [];
      if (!decks.length) throw new Error('Dek kosong');
      selectDeck(decks[0].id);
    })
    .catch(function () {
      deckTitleEl.textContent = 'Gagal memuat dek';
      speechNoteEl.hidden = false;
      speechNoteEl.textContent = 'Data flashcard tidak bisa dimuat. Pastikan halaman dibuka melalui server web (HTTP/HTTPS).';
    });
})();
