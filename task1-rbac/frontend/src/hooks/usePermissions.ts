import useAuth from "./useAuth"

const usePermissions = () => {
  const { user } = useAuth()
  const role = user?.role

  return {
    isAdmin: role === "admin",
    isManager: role === "manager",
    isMember: role === "member",
    canManageUsers: role === "admin",
    canViewMetrics: role === "admin" || role === "manager",
    canListUsers: role === "admin" || role === "manager",
  }
}

export default usePermissions
