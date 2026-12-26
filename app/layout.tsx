import type { Metadata } from 'next';
import './style.css';
export const metadata: Metadata = { title: 'Sone Hmat', description: 'Meet at Fresher Welcome' };
export default function RootLayout({children}:{children:React.ReactNode}) { return <html lang="en"><body>{children}</body></html> }
