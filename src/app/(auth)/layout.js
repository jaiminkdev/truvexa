export default function AuthLayout({ children }) {
  return (
    <main className="flex min-h-screen w-full min-w-0 items-center justify-center px-4 py-10">
      <div className="w-full min-w-0 max-w-md">{children}</div>
    </main>
  );
}
