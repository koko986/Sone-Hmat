import type { Metadata } from 'next';
import './style.css';
export const metadata: Metadata = { title: 'Sone Hmat · Find your people', description: 'New faces, shared moments. Meet someone new at Fresher Welcome.', icons: { icon:'/logo.svg',apple:'/logo.svg' } };
export default function RootLayout({children}:{children:React.ReactNode}) { return <html lang="en"><body>{children}</body></html> }
