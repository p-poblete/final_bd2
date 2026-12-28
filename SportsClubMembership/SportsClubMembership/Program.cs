using SportsClubMembership.Data;
using SportsClubMembership.Forms;

namespace SportsClubMembership
{
    internal static class Program
    {
        /// <summary>
        ///  The main entry point for the application.
        /// </summary>
        [STAThread]
        static void Main()
        {
            // To customize application configuration such as set high DPI settings or default font,
            // see https://aka.ms/applicationconfiguration.
            ApplicationConfiguration.Initialize();

            try
            {
                _ = new DbConnectionFactory();
            }
            catch (InvalidOperationException ex)
            {
                MessageBox.Show(ex.Message, "Configuración", MessageBoxButtons.OK, MessageBoxIcon.Error);
                return;
            }

            Application.Run(new Home());
        }
    }
}