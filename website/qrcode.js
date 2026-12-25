/* Compact ISO/IEC 18004 QR Code SVG Generator (Byte mode, EC Level M, Versions 1-10) */
(function (global) {
  'use strict';

  // Alignment pattern coordinates & EC/RS tables for Versions 1..10 (EC Level M)
  var VERSION_INFO = [
    null,
    { size: 21, totalCodewords: 26, ecPerBlock: 10, blocks: [1, 16, 0, 0], align: [] },
    { size: 25, totalCodewords: 44, ecPerBlock: 16, blocks: [1, 28, 0, 0], align: [6, 18] },
    { size: 29, totalCodewords: 70, ecPerBlock: 26, blocks: [1, 44, 0, 0], align: [6, 22] },
    { size: 33, totalCodewords: 100, ecPerBlock: 18, blocks: [2, 32, 0, 0], align: [6, 26] },
    { size: 37, totalCodewords: 134, ecPerBlock: 24, blocks: [2, 43, 0, 0], align: [6, 30] },
    { size: 41, totalCodewords: 172, ecPerBlock: 16, blocks: [4, 27, 0, 0], align: [6, 34] },
    { size: 45, totalCodewords: 196, ecPerBlock: 18, blocks: [4, 31, 0, 0], align: [6, 22, 38] },
    { size: 49, totalCodewords: 242, ecPerBlock: 22, blocks: [2, 38, 2, 39], align: [6, 24, 42] },
    { size: 53, totalCodewords: 292, ecPerBlock: 22, blocks: [3, 36, 2, 37], align: [6, 26, 46] },
    { size: 57, totalCodewords: 346, ecPerBlock: 26, blocks: [4, 43, 1, 44], align: [6, 28, 50] }
  ];

  // Version information bitstrings for versions 7..10 (18 bits)
  var VERSION_BITS = {
    7: 0x07C94,
    8: 0x085BC,
    9: 0x09A99,
    10: 0x0A4D3
  };

  // GF(256) log/exp tables with primitive polynomial 0x11d
  var EXP = new Array(256);
  var LOG = new Array(256);
  (function () {
    var x = 1;
    for (var i = 0; i < 255; i++) {
      EXP[i] = x;
      LOG[x] = i;
      x <<= 1;
      if (x & 0x100) x ^= 0x11d;
    }
    EXP[255] = EXP[0];
  })();

  function gfMul(a, b) {
    if (a === 0 || b === 0) return 0;
    return EXP[(LOG[a] + LOG[b]) % 255];
  }

  function rsGenerator(degree) {
    var poly = [1];
    for (var i = 0; i < degree; i++) {
      var next = new Array(poly.length + 1).fill(0);
      var factor = EXP[i];
      for (var j = 0; j < poly.length; j++) {
        next[j] ^= poly[j];
        next[j + 1] ^= gfMul(poly[j], factor);
      }
      poly = next;
    }
    return poly;
  }

  function rsRemainder(data, ecCount) {
    var gen = rsGenerator(ecCount);
    var res = new Array(ecCount).fill(0);
    for (var i = 0; i < data.length; i++) {
      var factor = data[i] ^ res[0];
      res.shift();
      res.push(0);
      if (factor !== 0) {
        for (var j = 0; j < ecCount; j++) {
          res[j] ^= gfMul(gen[j + 1], factor);
        }
      }
    }
    return res;
  }

  function utf8Bytes(str) {
    if (typeof TextEncoder !== 'undefined') {
      return Array.from(new TextEncoder().encode(str));
    }
    var out = [];
    for (var i = 0; i < str.length; i++) {
      out.push(str.charCodeAt(i) & 0xff);
    }
    return out;
  }

  function pickVersion(byteLen) {
    for (var v = 1; v < VERSION_INFO.length; v++) {
      var info = VERSION_INFO[v];
      var b = info.blocks;
      var dataCodewords = b[0] * b[1] + b[2] * b[3];
      var headerBits = 4 + (v >= 10 ? 16 : 8);
      var capacityBytes = Math.floor((dataCodewords * 8 - headerBits) / 8);
      if (byteLen <= capacityBytes) return v;
    }
    return VERSION_INFO.length - 1;
  }

  function buildCodewords(bytes, version) {
    var info = VERSION_INFO[version];
    var b = info.blocks;
    var dataCapacity = b[0] * b[1] + b[2] * b[3];
    var bits = [];

    function pushBits(val, len) {
      for (var i = len - 1; i >= 0; i--) {
        bits.push((val >>> i) & 1);
      }
    }

    // Mode 0100 (Byte), Char count
    pushBits(4, 4);
    pushBits(bytes.length, version >= 10 ? 16 : 8);
    for (var i = 0; i < bytes.length; i++) {
      pushBits(bytes[i], 8);
    }

    var totalDataBits = dataCapacity * 8;
    var term = Math.min(4, totalDataBits - bits.length);
    pushBits(0, term);
    while (bits.length % 8 !== 0) bits.push(0);

    var pad = [0xec, 0x11];
    var padIdx = 0;
    while (bits.length < totalDataBits) {
      pushBits(pad[padIdx % 2], 8);
      padIdx++;
    }

    var dataBytes = [];
    for (var k = 0; k < bits.length; k += 8) {
      var byteVal = 0;
      for (var j = 0; j < 8; j++) byteVal = (byteVal << 1) | bits[k + j];
      dataBytes.push(byteVal);
    }

    // Split into blocks & compute Reed-Solomon EC codewords
    var dataBlocks = [];
    var ecBlocks = [];
    var pos = 0;
    for (var g1 = 0; g1 < b[0]; g1++) {
      var blk1 = dataBytes.slice(pos, pos + b[1]);
      pos += b[1];
      dataBlocks.push(blk1);
      ecBlocks.push(rsRemainder(blk1, info.ecPerBlock));
    }
    for (var g2 = 0; g2 < b[2]; g2++) {
      var blk2 = dataBytes.slice(pos, pos + b[3]);
      pos += b[3];
      dataBlocks.push(blk2);
      ecBlocks.push(rsRemainder(blk2, info.ecPerBlock));
    }

    var interleaved = [];
    var maxDataLen = Math.max(b[1], b[3]);
    for (var c = 0; c < maxDataLen; c++) {
      for (var bi = 0; bi < dataBlocks.length; bi++) {
        if (c < dataBlocks[bi].length) interleaved.push(dataBlocks[bi][c]);
      }
    }
    for (var ec = 0; ec < info.ecPerBlock; ec++) {
      for (var bj = 0; bj < ecBlocks.length; bj++) {
        interleaved.push(ecBlocks[bj][ec]);
      }
    }

    var allBits = [];
    for (var idx = 0; idx < interleaved.length; idx++) {
      for (var bit = 7; bit >= 0; bit--) {
        allBits.push((interleaved[idx] >>> bit) & 1);
      }
    }
    // Reminder bits (Version 2..6 have 7, 7..10 have 0)
    var remBits = (version >= 2 && version <= 6) ? 7 : 0;
    for (var r = 0; r < remBits; r++) allBits.push(0);
    return allBits;
  }

  function createMatrix(version) {
    var info = VERSION_INFO[version];
    var n = info.size;
    var mods = Array.from({ length: n }, function () { return new Array(n).fill(false); });
    var isFunc = Array.from({ length: n }, function () { return new Array(n).fill(false); });

    function setFunc(r, c, val) {
      if (r >= 0 && r < n && c >= 0 && c < n) {
        mods[r][c] = val;
        isFunc[r][c] = true;
      }
    }

    function drawFinder(r, c) {
      for (var dy = -1; dy <= 7; dy++) {
        for (var dx = -1; dx <= 7; dx++) {
          var rr = r + dy;
          var cc = c + dx;
          if (rr < 0 || rr >= n || cc < 0 || cc >= n) continue;
          var inOuter = dx >= 0 && dx <= 6 && dy >= 0 && dy <= 6;
          var onBorder = dx === 0 || dx === 6 || dy === 0 || dy === 6;
          var inCenter = dx >= 2 && dx <= 4 && dy >= 2 && dy <= 4;
          setFunc(rr, cc, inOuter && (onBorder || inCenter));
        }
      }
    }

    drawFinder(0, 0);
    drawFinder(0, n - 7);
    drawFinder(n - 7, 0);

    // Alignment patterns
    var pos = info.align;
    for (var i = 0; i < pos.length; i++) {
      for (var j = 0; j < pos.length; j++) {
        var ar = pos[i];
        var ac = pos[j];
        if ((ar < 9 && ac < 9) || (ar < 9 && ac > n - 10) || (ar > n - 10 && ac < 9)) continue;
        for (var dy = -2; dy <= 2; dy++) {
          for (var dx = -2; dx <= 2; dx++) {
            var val = Math.abs(dx) === 2 || Math.abs(dy) === 2 || (dx === 0 && dy === 0);
            setFunc(ar + dy, ac + dx, val);
          }
        }
      }
    }

    // Timing patterns
    for (var t = 8; t < n - 8; t++) {
      setFunc(6, t, t % 2 === 0);
      setFunc(t, 6, t % 2 === 0);
    }

    // Dark module & reserve format info strips
    setFunc(n - 8, 8, true);
    for (var f = 0; f < 9; f++) {
      if (f !== 6) {
        isFunc[8][f] = true;
        isFunc[f][8] = true;
      }
    }
    for (var f2 = 0; f2 < 8; f2++) {
      isFunc[8][n - 1 - f2] = true;
      if (f2 < 7) isFunc[n - 1 - f2][8] = true;
    }

    // Version bits (versions 7..10)
    if (VERSION_BITS[version]) {
      var vbits = VERSION_BITS[version];
      for (var vi = 0; vi < 18; vi++) {
        var bit = ((vbits >>> vi) & 1) === 1;
        var a = Math.floor(vi / 3);
        var b = vi % 3 + n - 11;
        setFunc(a, b, bit);
        setFunc(b, a, bit);
      }
    }

    return { size: n, mods: mods, isFunc: isFunc };
  }

  function applyFormat(mods, mask) {
    var n = mods.length;
    // EC Level M = 00 -> data = (0 << 3) | mask; BCH(15,5) mod 0x537 + mask 0x5412
    var data = (0 << 3) | mask;
    var rem = data << 10;
    for (var i = 14; i >= 10; i--) {
      if ((rem >>> i) & 1) rem ^= 0x537 << (i - 10);
    }
    var bits = ((data << 10) | rem) ^ 0x5412;

    for (var k = 0; k < 6; k++) mods[8][k] = ((bits >>> (14 - k)) & 1) === 1;
    mods[8][7] = ((bits >>> 8) & 1) === 1;
    mods[8][8] = ((bits >>> 7) & 1) === 1;
    mods[7][8] = ((bits >>> 6) & 1) === 1;
    for (var k2 = 9; k2 < 15; k2++) mods[14 - k2][8] = ((bits >>> (14 - k2)) & 1) === 1;

    for (var r = 0; r < 7; r++) mods[n - 1 - r][8] = ((bits >>> (14 - r)) & 1) === 1;
    for (var c = 0; c < 8; c++) mods[8][n - 8 + c] = ((bits >>> (7 - c)) & 1) === 1;
  }

  function penaltyScore(mods) {
    var n = mods.length;
    var score = 0;
    for (var r = 0; r < n; r++) {
      var runCol = mods[r][0], runLen = 1;
      for (var c = 1; c < n; c++) {
        if (mods[r][c] === runCol) {
          runLen++;
          if (runLen === 5) score += 3;
          else if (runLen > 5) score += 1;
        } else {
          runCol = mods[r][c];
          runLen = 1;
        }
      }
    }
    for (var c2 = 0; c2 < n; c2++) {
      var runCol2 = mods[0][c2], runLen2 = 1;
      for (var r2 = 1; r2 < n; r2++) {
        if (mods[r2][c2] === runCol2) {
          runLen2++;
          if (runLen2 === 5) score += 3;
          else if (runLen2 > 5) score += 1;
        } else {
          runCol2 = mods[r2][c2];
          runLen2 = 1;
        }
      }
    }
    for (var r3 = 0; r3 < n - 1; r3++) {
      for (var c3 = 0; c3 < n - 1; c3++) {
        var b = mods[r3][c3];
        if (b === mods[r3][c3 + 1] && b === mods[r3 + 1][c3] && b === mods[r3 + 1][c3 + 1]) {
          score += 3;
        }
      }
    }
    return score;
  }

  function generateMatrix(text) {
    var bytes = utf8Bytes(String(text));
    var version = pickVersion(bytes.length);
    var bits = buildCodewords(bytes, version);
    var grid = createMatrix(version);
    var n = grid.size;

    // Place data codewords in zig-zag order
    var bitIdx = 0;
    for (var right = n - 1; right >= 1; right -= 2) {
      if (right === 6) right = 5;
      for (var vert = 0; vert < n; vert++) {
        for (var j = 0; j < 2; j++) {
          var col = right - j;
          var upward = ((right + 1) & 2) === 0;
          var row = upward ? n - 1 - vert : vert;
          if (!grid.isFunc[row][col] && bitIdx < bits.length) {
            grid.mods[row][col] = bits[bitIdx] === 1;
            bitIdx++;
          }
        }
      }
    }

    var bestMask = 0;
    var bestScore = Infinity;
    var bestMods = null;
    for (var mask = 0; mask < 8; mask++) {
      var candidate = grid.mods.map(function (row) { return row.slice(); });
      for (var r = 0; r < n; r++) {
        for (var c = 0; c < n; c++) {
          if (grid.isFunc[r][c]) continue;
          var invert = false;
          if (mask === 0) invert = (r + c) % 2 === 0;
          else if (mask === 1) invert = r % 2 === 0;
          else if (mask === 2) invert = c % 3 === 0;
          else if (mask === 3) invert = (r + c) % 3 === 0;
          else if (mask === 4) invert = (Math.floor(r / 2) + Math.floor(c / 3)) % 2 === 0;
          else if (mask === 5) invert = ((r * c) % 2) + ((r * c) % 3) === 0;
          else if (mask === 6) invert = (((r * c) % 2) + ((r * c) % 3)) % 2 === 0;
          else invert = (((r + c) % 2) + ((r * c) % 3)) % 2 === 0;
          if (invert) candidate[r][c] = !candidate[r][c];
        }
      }
      applyFormat(candidate, mask);
      var sc = penaltyScore(candidate);
      if (sc < bestScore) {
        bestScore = sc;
        bestMask = mask;
        bestMods = candidate;
      }
    }
    return bestMods;
  }

  function toSvg(text, darkColor) {
    var mods = generateMatrix(text);
    var n = mods.length;
    var quiet = 2;
    var viewSize = n + quiet * 2;
    var fill = darkColor || '#0D2B52';
    var paths = [];
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (mods[r][c]) {
          paths.push('M' + (c + quiet) + ',' + (r + quiet) + 'h1v1h-1z');
        }
      }
    }
    return (
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ' +
      viewSize + ' ' + viewSize +
      '" shape-rendering="crispEdges" role="img" aria-label="APK Download QR Code">' +
      '<rect width="100%" height="100%" fill="#FFFFFF"/>' +
      '<path d="' + paths.join('') + '" fill="' + fill + '"/>' +
      '</svg>'
    );
  }

  global.SiyaQr = {
    generateMatrix: generateMatrix,
    toSvg: toSvg
  };
})(window);
