import express, { Request, Response } from 'express';
import cors from 'cors';
import multer from 'multer';
import dotenv from 'dotenv';
import { scanReceiptFlow } from './flows/scanReceipt.flow.js';

export { scanReceipt } from './functions/scanReceipt.js';

dotenv.config();

const app = express();
const PORT = process.env.PORT || 3000;

const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 5 * 1024 * 1024 },
});

app.use(cors());
app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true, limit: '10mb' }));

app.get('/health', (_req: Request, res: Response) => {
  res.json({
    status: 'ok',
    service: 'ReceiptVault Genkit Server',
    timestamp: new Date().toISOString(),
  });
});

app.post(
  '/api/scan-receipt',
  upload.single('receipt'),
  async (req: Request, res: Response): Promise<void> => {
    try {
      let imageBase64: string | undefined = req.body.imageBase64;
      if (req.file) {
        imageBase64 = req.file.buffer.toString('base64');
      }
      if (!imageBase64) {
        res.status(400).json({ success: false, error: 'Missing imageBase64.' });
        return;
      }
      const data = await scanReceiptFlow({ imageBase64 });
      res.status(200).json({ success: true, data });
    } catch (error: any) {
      res.status(500).json({ success: false, error: error.message || 'Scan failed.' });
    }
  },
);

app.listen(PORT, () => {
  console.log(`ReceiptVault Genkit Server running on port ${PORT}`);
});
