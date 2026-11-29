const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');

function chunk(type, bytes) {
  const name = Buffer.from(type);
  let crc = -1;
  for (const byte of Buffer.concat([name, bytes])) {
    crc ^= byte;
    for (let bit = 0; bit < 8; bit++) crc = (crc >>> 1) ^ (crc & 1 ? 0xedb88320 : 0);
  }
  const length = Buffer.alloc(4);
  const checksum = Buffer.alloc(4);
  length.writeUInt32BE(bytes.length);
  checksum.writeUInt32BE((crc ^ -1) >>> 0);
  return Buffer.concat([length, name, bytes, checksum]);
}

const output = path.resolve(__dirname, '../web/icons');
fs.mkdirSync(output, {recursive:true});

const background = [125, 199, 231];
const ink = [21, 61, 87];
const face = [238, 249, 254];

function segmentDistance(x, y, ax, ay, bx, by) {
  const dx = bx - ax;
  const dy = by - ay;
  const along = Math.max(0, Math.min(1,
    ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)));
  return Math.hypot(x - ax - along * dx, y - ay - along * dy);
}

function roundedBoxDistance(x, y, halfWidth, halfHeight, radius) {
  const dx = Math.abs(x - 0.5) - halfWidth + radius;
  const dy = Math.abs(y - 0.56) - halfHeight + radius;
  return Math.hypot(Math.max(dx, 0), Math.max(dy, 0)) +
    Math.min(Math.max(dx, dy), 0) - radius;
}

function radioPixel(x, y) {
  const body = roundedBoxDistance(x, y, 0.275, 0.175, 0.074);
  if (body > 0) {
    const antenna = segmentDistance(x, y, 0.43, 0.40, 0.63, 0.248);
    return antenna < 0.019 ? ink : background;
  }
  if (body > -0.030) return ink;

  for (const grilleY of [0.507, 0.560, 0.613]) {
    if (segmentDistance(x, y, 0.32, grilleY, 0.50, grilleY) < 0.012) {
      return ink;
    }
  }
  if (Math.hypot(x - 0.646, y - 0.56) < 0.032) return ink;
  return face;
}

for (const size of [192, 512]) {
  const header = Buffer.alloc(13);
  header.writeUInt32BE(size, 0);
  header.writeUInt32BE(size, 4);
  header[8] = 8;
  header[9] = 2;
  const pixels = Buffer.alloc(size * (1 + size * 3));
  for (let row = 0; row < size; row++) {
    for (let col = 0; col < size; col++) {
      const index = row * (1 + size * 3) + 1 + col * 3;
      const topLeft = radioPixel((col + 0.25) / size, (row + 0.25) / size);
      const topRight = radioPixel((col + 0.75) / size, (row + 0.25) / size);
      const bottomLeft = radioPixel((col + 0.25) / size, (row + 0.75) / size);
      const bottomRight = radioPixel((col + 0.75) / size, (row + 0.75) / size);
      for (let channel = 0; channel < 3; channel++) {
        pixels[index + channel] = Math.round(
          (topLeft[channel] + topRight[channel] + bottomLeft[channel] + bottomRight[channel]) / 4);
      }
    }
  }
  fs.writeFileSync(path.join(output, 'icon-' + size + '.png'), Buffer.concat([
    Buffer.from([137,80,78,71,13,10,26,10]),chunk('IHDR', header),
    chunk('IDAT',zlib.deflateSync(pixels)),chunk('IEND', Buffer.alloc(0)),
  ]));
}
