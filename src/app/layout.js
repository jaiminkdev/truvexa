import "./globals.css";

export const metadata = {
  title: "Truvexa — Business Management",
  description: "A simpler way to manage everyday business operations."
};

export default function RootLayout({ children }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
