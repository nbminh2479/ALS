export default function DashboardLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  // TODO: Implement dashboard layout with sidebar navigation
  // - Sidebar: Overview, Users, Lessons, Topics, Reviews, Reports, Analytics, Settings
  // - Header: User avatar, role badge, logout
  // - Role-based menu visibility
  return (
    <div className="flex min-h-screen">
      {/* Sidebar */}
      <aside className="w-64 bg-gray-900 text-white">
        <nav className="p-4">
          <h1 className="text-xl font-bold mb-6">ALS Admin</h1>
          {/* Navigation items */}
        </nav>
      </aside>

      {/* Main content */}
      <main className="flex-1 p-6 bg-gray-50">
        {children}
      </main>
    </div>
  );
}
