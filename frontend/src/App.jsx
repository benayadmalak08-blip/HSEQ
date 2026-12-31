import { Routes, Route, Navigate } from 'react-router-dom'
import Login from './pages/Login'
import ChangePassword from './pages/ChangePassword'
import Dashboard from './pages/Dashboard'
import Users from './pages/admin/Users'
import Lookups from './pages/admin/Lookups'
import AuditLog from './pages/admin/AuditLog'
import Archiving from './pages/admin/Archiving'
import Support from './pages/admin/Support'
import Inbox from './pages/hq/Inbox'
import Registry from './pages/hq/Registry'
import ActionsList from './pages/hq/ActionsList'
import Weekly from './pages/hq/Weekly'
import WeeklyReport from './pages/hq/WeeklyReport'
import Monthly from './pages/hq/Monthly'
import MonthlyReport from './pages/hq/MonthlyReport'
import Figures from './pages/hq/Figures'
import CasesMap from './pages/hq/CasesMap'
import Stats from './pages/hq/Stats'
import Archive from './pages/hq/Archive'
import Import from './pages/hq/Import'
import Notifications from './pages/account/Notifications'
import Settings from './pages/account/Settings'
import ConsolidatedWeekly from './pages/hq/ConsolidatedWeekly'
import ConsolidatedWeeklyReport from './pages/hq/ConsolidatedWeeklyReport'
import ConsolidatedMonthly from './pages/hq/ConsolidatedMonthly'
import ConsolidatedMonthlyReport from './pages/hq/ConsolidatedMonthlyReport'
import CasePage from './pages/hq/CasePage'
import ProtectedRoute from './components/ProtectedRoute'
import AppLayout from './components/AppLayout'

export default function App() {
  return (
    <Routes>
      <Route path="/login" element={<Login />} />

      <Route
        path="/change-password"
        element={
          <ProtectedRoute>
            <ChangePassword />
          </ProtectedRoute>
        }
      />

      <Route
        element={
          <ProtectedRoute>
            <AppLayout />
          </ProtectedRoute>
        }
      >
        <Route path="/" element={<Dashboard />} />
        <Route path="/admin/users" element={<Users />} />
        <Route path="/admin/lookups" element={<Lookups />} />
        <Route path="/admin/audit-logs" element={<AuditLog />} />       
        <Route path="/admin/archiving" element={<Archiving />} />
       <Route path="/admin/support" element={<Support />} />  
        <Route path="/inbox" element={<Inbox />} />
        <Route path="/registry" element={<Registry />} />
        <Route path="/actions" element={<ActionsList />} />
        <Route path="/weekly" element={<Weekly />} />
        <Route path="/weekly-reports/:id" element={<WeeklyReport />} />
        <Route path="/monthly" element={<Monthly />} />
        <Route path="/monthly-reports/:id" element={<MonthlyReport />} />
        <Route path="/figures" element={<Figures />} />
        <Route path="/map" element={<CasesMap />} />
        <Route path="/stats" element={<Stats />} />
        <Route path="/archive" element={<Archive />} />
                <Route path="/import" element={<Import />} />
                <Route path="/notifications" element={<Notifications />} />
        <Route path="/settings" element={<Settings />} />
                <Route path="/consolidated-weekly" element={<ConsolidatedWeekly />} />
        <Route path="/consolidated-weekly/:id" element={<ConsolidatedWeeklyReport />} />
                <Route path="/consolidated-monthly" element={<ConsolidatedMonthly />} />
        <Route path="/consolidated-monthly/:id" element={<ConsolidatedMonthlyReport />} />
        <Route path="/cases/:id" element={<CasePage />} />
      </Route>

      <Route path="*" element={<Navigate to="/" replace />} />
    </Routes>
  )
}