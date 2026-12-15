import { ai } from '../genkit.config.js';
import {
  ScanReceiptInputSchema,
  ScanReceiptOutputSchema,
} from '../schemas/receipt.schema.js';

export const MAX_IMAGE_BYTES = 500 * 1024;
export const MAX_IMAGE_LONG_SIDE = 1600;

export function getImageDimensions(buf: Buffer): { width: number; height: number } | null {
  if (buf.length < 24) return null;
  if (buf[0] === 0x89 && buf[1] === 0x50 && buf[2] === 0x4e && buf[3] === 0x47) {
    return {
      width: buf.readUInt32BE(16),
      height: buf.readUInt32BE(20),
    };
  }
  if (buf[0] === 0xff && buf[1] === 0xd8) {
    let offset = 2;
    while (offset + 9 < buf.length) {
      if (buf[offset] !== 0xff) break;
      const marker = buf[offset + 1];
      const len = buf.readUInt16BE(offset + 2);
      if (marker >= 0xc0 && marker <= 0xc3) {
        return {
          height: buf.readUInt16BE(offset + 5),
          width: buf.readUInt16BE(offset + 7),
        };
      }
      if (len < 2) break;
      offset += 2 + len;
    }
  }
  return null;
}

export function validateReceiptImage(imageBase64: string): void {
  const buf = Buffer.from(imageBase64, 'base64');
  if (buf.length > MAX_IMAGE_BYTES) {
    throw new Error('Image exceeds 500KB limit');
  }
  const dims = getImageDimensions(buf);
  if (dims && (dims.width > MAX_IMAGE_LONG_SIDE || dims.height > MAX_IMAGE_LONG_SIDE)) {
    throw new Error('Image exceeds 1600px limit');
  }
}

export const scanReceiptFlow = ai.defineFlow(
  {
    name: 'scanReceiptFlow',
    inputSchema: ScanReceiptInputSchema,
    outputSchema: ScanReceiptOutputSchema,
  },
  async ({ imageBase64 }) => {
    validateReceiptImage(imageBase64);

    const { output } = await ai.generate({
      model: 'googleai/gemini-2.5-flash-lite',
      config: {
        maxOutputTokens: 800,
        thinkingConfig: { thinkingBudget: 0 },
      },
      prompt: [
        {
          text:
            'Copy values exactly as printed. Never calculate. Use null if not visible. ' +
            'Include every item row (use null if amount is unreadable). ' +
            'Dates in DD/MM/YYYY -> return YYYY-MM-DD. ' +
            'tax is the sum of printed GST/CGST/SGST/VAT or null. ' +
            'total_amount is the printed Net/Grand/Total only. ' +
            'warranty_months only for warranty cards.',
        },
        {
          media: {
            url: `data:image/jpeg;base64,${imageBase64}`,
            contentType: 'image/jpeg',
          },
        },
      ],
      output: { schema: ScanReceiptOutputSchema },
    });

    if (!output) {
      throw new Error('Model returned empty output for scanReceiptFlow');
    }
    return output;
  },
);

