using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Text;
using System.Globalization;
using System.Reflection;
using System.Windows.Forms;

[assembly: AssemblyTitle("Prumo - Manutenção do Windows")]
[assembly: AssemblyDescription("Diagnóstico local e manutenção conservadora do Windows")]
[assembly: AssemblyCompany("MiguelDev")]
[assembly: AssemblyProduct("Prumo")]
[assembly: AssemblyCopyright("Copyright (C) 2026 MiguelDev. Licença MIT.")]
[assembly: AssemblyTrademark("Prumo")]
[assembly: AssemblyVersion("2.0.0.0")]
[assembly: AssemblyFileVersion("2.0.0.0")]
[assembly: AssemblyInformationalVersion("2.0.0")]
internal sealed class PrumoForm : Form
{
    private readonly string scriptPath;
    private readonly string reportPath;
    private readonly TextBox output;
    private readonly Label status;
    private readonly Button cancelButton;
    private readonly Button[] actionButtons;
    private readonly Timer pollTimer;
    private Process currentProcess;
    private bool restartPending;
    private string currentAction;
    private readonly object outputSync = new object();
    private readonly StringBuilder outputBuffer = new StringBuilder();
    private readonly ToolTip helpTips;

    private static readonly Color Ink = Color.FromArgb(35, 43, 42);
    private static readonly Color Muted = Color.FromArgb(104, 114, 110);
    private static readonly Color Paper = Color.FromArgb(245, 246, 242);
    private static readonly Color Green = Color.FromArgb(74, 119, 95);

    public PrumoForm()
    {
        string baseDirectory = AppDomain.CurrentDomain.BaseDirectory;
        scriptPath = Path.Combine(baseDirectory, "Prumo.ps1");
        string documents = Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments);
        reportPath = Path.Combine(documents, "Prumo", "Relatorios");
        Directory.CreateDirectory(reportPath);

        Text = "Prumo | Manutenção do Windows";
        StartPosition = FormStartPosition.CenterScreen;
        ClientSize = new Size(760, 540);
        MinimumSize = new Size(760, 540);
        BackColor = Paper;
        ForeColor = Ink;
        Font = new Font("Segoe UI", 9F, FontStyle.Regular);
        FormBorderStyle = FormBorderStyle.FixedSingle;
        MaximizeBox = false;

        Panel header = new Panel { Dock = DockStyle.Fill, Height = 90, BackColor = Ink };
        Label title = new Label
        {
            Text = "Prumo",
            ForeColor = Color.White,
            Font = new Font("Segoe UI Semibold", 23F, FontStyle.Bold),
            AutoSize = true,
            Location = new Point(24, 10)
        };
        Label subtitle = new Label
        {
            Text = "Manutenção do Windows, com critério.",
            ForeColor = Color.FromArgb(211, 219, 213),
            Font = new Font("Segoe UI", 10F),
            AutoSize = true,
            Location = new Point(28, 56)
        };
        Label version = new Label
        {
            Text = "VERSÃO 2.0.0",
            ForeColor = Color.FromArgb(190, 204, 194),
            Font = new Font("Segoe UI", 8F, FontStyle.Bold),
            AutoSize = true,
            Anchor = AnchorStyles.Top | AnchorStyles.Right,
            Location = new Point(646, 24)
        };
        header.Controls.Add(title);
        header.Controls.Add(subtitle);
        header.Controls.Add(version);

        Label section = new Label
        {
            Text = "O QUE VOCÊ QUER FAZER?",
            ForeColor = Muted,
            Font = new Font("Segoe UI", 8F, FontStyle.Bold),
            Dock = DockStyle.Fill,
            Height = 28,
            Padding = new Padding(24, 9, 0, 0)
        };

        TableLayoutPanel actions = new TableLayoutPanel
        {
            Dock = DockStyle.Fill,
            Height = 132,
            Padding = new Padding(18, 2, 18, 4),
            ColumnCount = 2,
            RowCount = 2,
            BackColor = Paper
        };
        actions.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50F));
        actions.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 50F));
        actions.RowStyles.Add(new RowStyle(SizeType.Percent, 50F));
        actions.RowStyles.Add(new RowStyle(SizeType.Percent, 50F));

        Button overviewButton = MakeActionButton("Visão geral", "RAM, disco, processador e estado do sistema.");
        Button cleanupButton = MakeActionButton("Limpeza segura", "Mostra uma prévia antes de remover temporários antigos.");
        Button auditButton = MakeActionButton("Analisar arquivos", "Lista arquivos grandes e duplicatas confirmadas.");
        Button batteryButton = MakeActionButton("Relatório da bateria", "Gera um relatório do Windows, quando disponível.");
        overviewButton.Click += delegate { RunAction("Overview", "Consultando o estado do computador..."); };
        cleanupButton.Click += delegate { RunAction("CleanupPreview", "Analisando temporários elegíveis. Nenhum arquivo será removido nesta etapa..."); };
        auditButton.Click += delegate { RunAction("Audit", "Analisando pastas pessoais. A varredura tem limite de tempo e quantidade de arquivos."); };
        batteryButton.Click += delegate { RunAction("Battery", "Solicitando relatório de bateria ao Windows..."); };

        helpTips = new ToolTip
        {
            AutoPopDelay = 15000,
            InitialDelay = 350,
            ReshowDelay = 150,
            ShowAlways = true
        };
        helpTips.SetToolTip(overviewButton, "SOMENTE LEITURA. Consulta Windows, CPU, RAM, disco, inicialização, Defender, unidades e processos. Cria relatório local; ele pode conter nome do computador, caminhos e processos.");
        helpTips.SetToolTip(cleanupButton, "ALTERA ARQUIVOS SOMENTE APÓS CONFIRMAÇÃO. Considera arquivos com atributos comuns e mais de 7 dias, diretamente na TEMP da conta atual. Não percorre subpastas. Temporários antigos ainda podem ser usados por aplicativos; feche instalações, atualizações e exportações antes de confirmar. Arquivos bloqueados, sem permissão ou com atributos incomuns são ignorados.");
        helpTips.SetToolTip(auditButton, "SOMENTE LEITURA. Procura arquivos de 50 MB ou mais e duplicatas exatas por SHA-256 em pastas pessoais. Limite de 20.000 arquivos ou 45 segundos; pode usar disco e CPU durante os hashes. Não apaga nada.");
        helpTips.SetToolTip(batteryButton, "CRIA UM RELATÓRIO HTML LOCAL. Solicita informações de bateria ao Windows. Pode não estar disponível em computadores sem bateria ou sem dados de firmware.");
        actions.Controls.Add(overviewButton, 0, 0);
        actions.Controls.Add(cleanupButton, 1, 0);
        actions.Controls.Add(auditButton, 0, 1);
        actions.Controls.Add(batteryButton, 1, 1);
        actionButtons = new Button[] { overviewButton, cleanupButton, auditButton, batteryButton };

        Label shortcutsTitle = new Label
        {
            Text = "ATALHOS DO WINDOWS",
            ForeColor = Muted,
            Font = new Font("Segoe UI", 8F, FontStyle.Bold),
            Dock = DockStyle.Fill,
            Height = 26,
            Padding = new Padding(24, 6, 0, 0)
        };

        FlowLayoutPanel shortcuts = new FlowLayoutPanel
        {
            Dock = DockStyle.Fill,
            Height = 60,
            Padding = new Padding(16, 0, 12, 0),
            WrapContents = true,
            BackColor = Paper
        };
        shortcuts.Controls.Add(MakeLinkButton("Gerenciador de Tarefas", delegate { Launch("taskmgr.exe", null); }, "Abre o Gerenciador de Tarefas. O Prumo não encerra processos; finalizar itens desconhecidos pode fechar programas ou serviços."));
        shortcuts.Controls.Add(MakeLinkButton("Inicialização", delegate { Launch("ms-settings:startupapps", null); }, "Abre a lista de aplicativos que iniciam com o Windows. O Prumo não altera a lista; desativar um item pode impedir que ele inicie automaticamente."));
        shortcuts.Controls.Add(MakeLinkButton("Armazenamento", delegate { Launch("ms-settings:storagesense", null); }, "Abre as configurações de armazenamento. Revise cada opção antes de ativar limpeza automática; o Windows pode remover itens conforme as regras selecionadas."));
        shortcuts.Controls.Add(MakeLinkButton("Lixeira", delegate { Launch("explorer.exe", "shell:RecycleBinFolder"); }, "Somente abre a Lixeira. O Prumo não a esvazia."));
        shortcuts.Controls.Add(MakeLinkButton("Windows Update", delegate { Launch("ms-settings:windowsupdate", null); }, "Abre as configurações de atualização. O Prumo não pausa, desativa nem instala atualizações."));
        shortcuts.Controls.Add(MakeLinkButton("Segurança", delegate { Launch("windowsdefender:", null); }, "Abre a Segurança do Windows. O Prumo não desativa o Defender nem muda as proteções."));
        shortcuts.Controls.Add(MakeLinkButton("Relatórios", delegate { Launch("explorer.exe", "\"" + reportPath + "\""); }));
        shortcuts.Controls.Add(MakeLinkButton("Guia de uso", delegate { OpenGuide(baseDirectory); }, "Abre o guia completo com finalidade, instruções, alterações, riscos e limitações de cada recurso."));
        shortcuts.Controls.Add(MakeLinkButton("Pasta TEMP", delegate { Launch("explorer.exe", "\"" + Path.GetTempPath() + "\""); }));

        Label logTitle = new Label
        {
            Text = "ATIVIDADE",
            ForeColor = Muted,
            Font = new Font("Segoe UI", 8F, FontStyle.Bold),
            Dock = DockStyle.Fill,
            Height = 27,
            Padding = new Padding(24, 7, 0, 0)
        };

        output = new TextBox
        {
            Dock = DockStyle.Fill,
            Multiline = true,
            ReadOnly = true,
            ScrollBars = ScrollBars.Vertical,
            BackColor = Color.FromArgb(250, 251, 248),
            ForeColor = Color.FromArgb(54, 62, 59),
            BorderStyle = BorderStyle.FixedSingle,
            Font = new Font("Consolas", 8.5F),
            Margin = new Padding(0),
            WordWrap = true
        };
        Panel outputPanel = new Panel { Dock = DockStyle.Fill, Padding = new Padding(19, 0, 19, 8), BackColor = Paper };
        outputPanel.Controls.Add(output);

        Panel footer = new Panel { Dock = DockStyle.Fill, Height = 45, BackColor = Color.FromArgb(235, 238, 232) };
        status = new Label
        {
            Text = "Pronto. Nenhuma alteração foi feita ainda.",
            AutoSize = false,
            ForeColor = Muted,
            Location = new Point(24, 13),
            Size = new Size(420, 20),
            Font = new Font("Segoe UI", 8.5F)
        };
        cancelButton = new Button
        {
            Text = "Cancelar tarefa",
            Enabled = false,
            FlatStyle = FlatStyle.Flat,
            ForeColor = Ink,
            BackColor = Color.FromArgb(225, 229, 222),
            Size = new Size(112, 28),
            Anchor = AnchorStyles.Top | AnchorStyles.Right,
            Location = new Point(480, 8)
        };
        cancelButton.FlatAppearance.BorderSize = 0;
        helpTips.SetToolTip(cancelButton, "Interrompe a tarefa em andamento após confirmação. Não desfaz etapas que já terminaram. Durante um contador de reinicialização, este botão passa a cancelar o reinício.");
        cancelButton.Click += delegate { if (restartPending) CancelRestart(); else CancelCurrent(); };
        Button restartButton = new Button
        {
            Text = "Reiniciar PC",
            FlatStyle = FlatStyle.Flat,
            ForeColor = Color.White,
            BackColor = Green,
            Size = new Size(100, 28),
            Anchor = AnchorStyles.Top | AnchorStyles.Right,
            Location = new Point(630, 8)
        };
        restartButton.FlatAppearance.BorderSize = 0;
        helpTips.SetToolTip(restartButton, "Agenda a reinicialização para 60 segundos após confirmação. Salve tudo antes: aplicativos serão fechados e trabalhos não salvos podem ser perdidos.");
        restartButton.Click += delegate { RequestRestart(); };
        footer.Controls.Add(status);
        footer.Controls.Add(cancelButton);
        footer.Controls.Add(restartButton);

        TableLayoutPanel layout = new TableLayoutPanel
        {
            Dock = DockStyle.Fill,
            ColumnCount = 1,
            RowCount = 8,
            BackColor = Paper,
            Margin = new Padding(0),
            Padding = new Padding(0)
        };
        layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 90F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 28F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 132F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 26F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 60F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 27F));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 49F));
        layout.Controls.Add(header, 0, 0);
        layout.Controls.Add(section, 0, 1);
        layout.Controls.Add(actions, 0, 2);
        layout.Controls.Add(shortcutsTitle, 0, 3);
        layout.Controls.Add(shortcuts, 0, 4);
        layout.Controls.Add(logTitle, 0, 5);
        layout.Controls.Add(outputPanel, 0, 6);
        layout.Controls.Add(footer, 0, 7);
        Controls.Add(layout);

        pollTimer = new Timer { Interval = 350 };
        pollTimer.Tick += PollProcess;
        FormClosing += OnFormClosing;
        Shown += delegate
        {
            AppendLine("Prumo iniciado. As tarefas são executadas localmente.");
            RunAction("Overview", "Lendo informações do computador...");
        };
    }

    private Button MakeActionButton(string title, string description)
    {
        Button button = new Button
        {
            Dock = DockStyle.Fill,
            Text = title + Environment.NewLine + description,
            TextAlign = ContentAlignment.MiddleLeft,
            Padding = new Padding(13, 8, 8, 7),
            FlatStyle = FlatStyle.Flat,
            BackColor = Color.White,
            ForeColor = Ink,
            Font = new Font("Segoe UI", 9.5F, FontStyle.Bold),
            Margin = new Padding(5)
        };
        button.FlatAppearance.BorderColor = Color.FromArgb(220, 225, 217);
        button.FlatAppearance.BorderSize = 1;
        button.FlatAppearance.MouseOverBackColor = Color.FromArgb(239, 244, 237);
        return button;
    }

    private Button MakeLinkButton(string text, Action action, string description = null)
    {
        Button button = new Button
        {
            Text = text,
            AutoSize = true,
            Height = 28,
            FlatStyle = FlatStyle.Flat,
            BackColor = Paper,
            ForeColor = Green,
            Font = new Font("Segoe UI", 8F, FontStyle.Regular),
            Margin = new Padding(4, 0, 4, 0),
            Padding = new Padding(4, 0, 4, 0)
        };
        button.FlatAppearance.BorderSize = 0;
        button.Click += delegate { action(); };
        if (String.IsNullOrEmpty(description))
        {
            if (text == "Relatórios") description = "Abre relatórios e logs locais. Eles podem conter caminhos, nomes de arquivos, processos e dados do computador; revise antes de compartilhar.";
            else if (text == "Pasta TEMP") description = "Abre a pasta TEMP da conta atual. Este atalho não exclui nada; evite apagar manualmente arquivos desconhecidos.";
        }
        if (!String.IsNullOrEmpty(description)) helpTips.SetToolTip(button, description);
        return button;
    }

    private void RunAction(string action, string message)
    {
        RunAction(action, message, null);
    }

    private void RunAction(string action, string message, string previewPath)
    {
        if (currentProcess != null && !currentProcess.HasExited) return;
        if (!File.Exists(scriptPath))
        {
            MessageBox.Show("O arquivo Prumo.ps1 não foi encontrado. Mantenha-o na mesma pasta de Prumo.exe.", "Arquivo ausente", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return;
        }
        output.Clear();
        lock (outputSync) { outputBuffer.Length = 0; }
        currentAction = action;
        AppendLine(message);
        SetBusy(true);
        status.Text = "Em andamento...";

        string windows = Environment.GetFolderPath(Environment.SpecialFolder.Windows);
        string powershell = Path.Combine(windows, "System32", "WindowsPowerShell", "v1.0", "powershell.exe");
        if (!File.Exists(powershell)) powershell = "powershell.exe";

        string arguments = "-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File " + QuoteArgument(scriptPath) + " -Action " + action;
        if (!String.IsNullOrEmpty(previewPath)) arguments += " -PreviewPath " + QuoteArgument(previewPath);

        ProcessStartInfo info = new ProcessStartInfo
        {
            FileName = powershell,
            Arguments = arguments,
            WorkingDirectory = Path.GetDirectoryName(scriptPath),
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            StandardOutputEncoding = Encoding.UTF8,
            StandardErrorEncoding = Encoding.UTF8
        };

        try
        {
            currentProcess = new Process { StartInfo = info, EnableRaisingEvents = true };
            currentProcess.OutputDataReceived += delegate(object sender, DataReceivedEventArgs e) { if (e.Data != null) AppendLine(e.Data); };
            currentProcess.ErrorDataReceived += delegate(object sender, DataReceivedEventArgs e) { if (e.Data != null) AppendLine("AVISO: " + e.Data); };
            if (!currentProcess.Start()) throw new InvalidOperationException("O PowerShell não iniciou.");
            currentProcess.BeginOutputReadLine();
            currentProcess.BeginErrorReadLine();
            pollTimer.Start();
        }
        catch (Exception ex)
        {
            if (currentProcess != null) { currentProcess.Dispose(); currentProcess = null; }
            currentAction = null;
            SetBusy(false);
            status.Text = "Não foi possível iniciar a tarefa.";
            AppendLine("Falha ao iniciar: " + ex.Message);
        }
    }

    private void PollProcess(object sender, EventArgs e)
    {
        if (currentProcess == null) { pollTimer.Stop(); return; }
        try
        {
            if (!currentProcess.HasExited) return;
            currentProcess.WaitForExit();
            int exitCode = currentProcess.ExitCode;
            string finishedAction = currentAction;
            string capturedOutput;
            lock (outputSync) { capturedOutput = outputBuffer.ToString(); }

            currentProcess.Dispose();
            currentProcess = null;
            currentAction = null;
            pollTimer.Stop();
            SetBusy(false);
            status.Text = exitCode == 0 ? "Concluído. Consulte o relatório, se houver." : "A tarefa terminou com avisos ou erro.";
            AppendLine(exitCode == 0 ? "Tarefa concluída." : "A tarefa terminou com código " + exitCode + ". Consulte o log.");

            if (finishedAction == "CleanupPreview" && exitCode == 0)
                HandleCleanupPreview(capturedOutput);
        }
        catch (Exception ex)
        {
            AppendLine("Não foi possível consultar o processo: " + ex.Message);
        }
    }

    private void HandleCleanupPreview(string capturedOutput)
    {
        string marker = null;
        string[] lines = capturedOutput.Split(new string[] { "\r\n", "\n" }, StringSplitOptions.None);
        foreach (string line in lines)
        {
            if (line.StartsWith("PRUMO_CLEANUP_PREVIEW|", StringComparison.Ordinal))
                marker = line;
        }

        if (String.IsNullOrEmpty(marker))
        {
            status.Text = "Não foi possível interpretar a prévia.";
            MessageBox.Show("O PowerShell terminou sem retornar os dados esperados da prévia. Nenhum arquivo foi removido.", "Prévia indisponível", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return;
        }

        string[] parts = marker.Split('|');
        int count;
        long bytes;
        int skipped;
        if (parts.Length != 7 ||
            !Int32.TryParse(parts[1], NumberStyles.Integer, CultureInfo.InvariantCulture, out count) ||
            !Int64.TryParse(parts[2], NumberStyles.Integer, CultureInfo.InvariantCulture, out bytes) ||
            !Int32.TryParse(parts[3], NumberStyles.Integer, CultureInfo.InvariantCulture, out skipped))
        {
            status.Text = "Dados da prévia inválidos.";
            MessageBox.Show("Os dados retornados pela prévia estão incompletos. Nada foi removido.", "Prévia inválida", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return;
        }

        if (count < 0 || bytes < 0 || skipped < 0)
        {
            status.Text = "Dados da prévia inválidos.";
            MessageBox.Show("A prévia retornou valores negativos ou inconsistentes. Nenhum arquivo foi removido.", "Prévia inválida", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return;
        }

        string previewPath;
        string namesText;
        string errorText;
        try
        {
            previewPath = Encoding.UTF8.GetString(Convert.FromBase64String(parts[4]));
            namesText = Encoding.UTF8.GetString(Convert.FromBase64String(parts[5]));
            errorText = Encoding.UTF8.GetString(Convert.FromBase64String(parts[6]));
        }
        catch (FormatException)
        {
            status.Text = "Não foi possível interpretar a prévia.";
            MessageBox.Show("Os dados da prévia estão corrompidos. Nenhum arquivo foi removido.", "Prévia inválida", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return;
        }

        if (!String.IsNullOrEmpty(errorText))
        {
            DeletePreviewFile(previewPath);
            status.Text = "Não foi possível analisar a pasta TEMP.";
            MessageBox.Show("A pasta de temporários não pôde ser analisada. Nenhum arquivo foi removido.\n\nDetalhe: " + errorText, "Falha na prévia", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return;
        }

        if (count <= 0 || String.IsNullOrEmpty(previewPath))
        {
            DeletePreviewFile(previewPath);
            status.Text = "Nenhum temporário elegível foi encontrado.";
            AppendLine("Nenhum arquivo elegível. Nada foi removido.");
            MessageBox.Show("Não foram encontrados arquivos comuns com mais de 7 dias diretamente na TEMP do usuário.\n\nNada foi alterado.", "Limpeza segura", MessageBoxButtons.OK, MessageBoxIcon.Information);
            return;
        }

        string[] names = namesText.Split(new string[] { "\r\n", "\n" }, StringSplitOptions.RemoveEmptyEntries);
        StringBuilder message = new StringBuilder();
        message.AppendLine("A prévia encontrou " + count.ToString("N0", CultureInfo.GetCultureInfo("pt-BR")) + " arquivo(s).");
        message.AppendLine("Espaço estimado: " + (bytes / 1048576.0).ToString("N2", CultureInfo.GetCultureInfo("pt-BR")) + " MB.");
        message.AppendLine("Itens ignorados por atributos especiais/incomuns: " + skipped.ToString("N0", CultureInfo.GetCultureInfo("pt-BR")) + ".");
        message.AppendLine();
        message.AppendLine("Critérios: arquivos com atributos comuns, modificados há mais de 7 dias e diretamente na TEMP da conta atual.");
        message.AppendLine("Ficam fora: subpastas, TEMP do Windows, arquivos ocultos, de sistema, somente leitura, compactados, criptografados, offline/nuvem, links e atributos desconhecidos.");
        message.AppendLine();
        message.AppendLine("Riscos e limites: um temporário antigo ainda pode ser necessário a um aplicativo. Feche instalações, atualizações e exportações antes de confirmar. Arquivos bloqueados, sem permissão ou alterados depois da prévia serão ignorados.");
        message.AppendLine();
        message.AppendLine("Primeiros arquivos da lista:");
        foreach (string name in names) message.AppendLine(" - " + name);
        if (count > names.Length) message.AppendLine(" ... e mais " + (count - names.Length) + " arquivo(s).");
        message.AppendLine();
        message.Append("Deseja executar a limpeza desta prévia? A lista expira em 10 minutos e será usada uma única vez.");

        DialogResult answer = MessageBox.Show(message.ToString(), "Revisar prévia da limpeza", MessageBoxButtons.YesNo, MessageBoxIcon.Warning);
        if (answer == DialogResult.Yes)
        {
            RunAction("CleanupExecute", "Revalidando a prévia e removendo apenas os arquivos aprovados...", previewPath);
        }
        else
        {
            DeletePreviewFile(previewPath);
            status.Text = "Limpeza cancelada. Nenhum arquivo foi removido.";
            AppendLine("Limpeza cancelada pelo usuário. Nenhum arquivo foi removido.");
        }
    }

    private void DeletePreviewFile(string path)
    {
        if (String.IsNullOrEmpty(path)) return;
        try
        {
            string pendingRoot = Path.GetFullPath(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Prumo", "PendingCleanup")).TrimEnd(Path.DirectorySeparatorChar);
            string fullPath = Path.GetFullPath(path);
            string parent = Path.GetDirectoryName(fullPath).TrimEnd(Path.DirectorySeparatorChar);
            string name = Path.GetFileName(fullPath);
            if (String.Equals(parent, pendingRoot, StringComparison.OrdinalIgnoreCase) &&
                name.StartsWith("Cleanup-", StringComparison.OrdinalIgnoreCase) &&
                name.EndsWith(".json", StringComparison.OrdinalIgnoreCase) &&
                File.Exists(fullPath))
                File.Delete(fullPath);
        }
        catch { }
    }

    private static string QuoteArgument(string value)
    {
        return "\"" + value.Replace("\"", "\\\"") + "\"";
    }

    private void AppendLine(string line)
    {
        if (line == null) return;
        lock (outputSync) { outputBuffer.AppendLine(line); }
        if (IsDisposed || !IsHandleCreated) return;
        if (InvokeRequired)
        {
            try { BeginInvoke(new Action<string>(AppendLineToControl), line); } catch { }
            return;
        }
        AppendLineToControl(line);
    }

    private void AppendLineToControl(string line)
    {
        if (IsDisposed || !IsHandleCreated) return;
        output.AppendText(line + Environment.NewLine);
    }

    private void SetBusy(bool busy)
    {
        foreach (Button button in actionButtons) button.Enabled = !busy;
        cancelButton.Enabled = busy;
    }

    private void CancelCurrent()
    {
        if (currentProcess == null || currentProcess.HasExited) return;
        DialogResult answer = MessageBox.Show("Interromper a tarefa atual? O relatório pode ficar incompleto.", "Cancelar tarefa", MessageBoxButtons.YesNo, MessageBoxIcon.Warning);
        if (answer != DialogResult.Yes) return;
        try { currentProcess.Kill(); } catch { }
        status.Text = "Tarefa interrompida.";
        AppendLine("Interrupção solicitada pelo usuário.");
    }

    private void Launch(string file, string args)
    {
        try
        {
            ProcessStartInfo info = new ProcessStartInfo { FileName = file, UseShellExecute = true };
            if (!String.IsNullOrEmpty(args)) info.Arguments = args;
            Process.Start(info);
        }
        catch (Exception ex)
        {
            MessageBox.Show("Não foi possível abrir este recurso do Windows.\n" + ex.Message, "Atalho", MessageBoxButtons.OK, MessageBoxIcon.Information);
        }
    }

    private void OpenGuide(string baseDirectory)
    {
        string guide = Path.Combine(baseDirectory, "GUIA.md");
        if (!File.Exists(guide))
        {
            MessageBox.Show("O arquivo GUIA.md não foi encontrado nesta pasta. Consulte o arquivo README ou a pasta docs do projeto.", "Guia ausente", MessageBoxButtons.OK, MessageBoxIcon.Information);
            return;
        }
        Launch("notepad.exe", QuoteArgument(guide));
    }
    private void RequestRestart()
    {
        DialogResult answer = MessageBox.Show(
            "O Windows será reiniciado em 60 segundos. Salve seus arquivos antes de continuar.\n\nVocê pode cancelar o contador pelo botão 'Cancelar reinício' ou pelo comando shutdown /a.",
            "Confirmar reinicialização", MessageBoxButtons.YesNo, MessageBoxIcon.Warning);
        if (answer != DialogResult.Yes) return;
        try
        {
            Process.Start(new ProcessStartInfo
            {
                FileName = "shutdown.exe",
                Arguments = "/r /t 60 /c \"Reinicialização solicitada pelo Prumo\"",
                UseShellExecute = false,
                CreateNoWindow = true
            });
            status.Text = "Reinicialização agendada para 60 segundos.";
            // The footer button changes to a cancellation action until the timer is cleared.
            AppendLine("Reinicialização agendada. Para cancelar, use o botão Cancelar reinício abaixo ou execute shutdown /a.");
            restartPending = true;
            cancelButton.Text = "Cancelar reinício";
            cancelButton.Enabled = true;
        }
        catch (Exception ex) { MessageBox.Show("Não foi possível agendar a reinicialização.\n" + ex.Message, "Reinicialização", MessageBoxButtons.OK, MessageBoxIcon.Error); }
    }

    private void CancelRestart()
    {
        try
        {
            Process.Start(new ProcessStartInfo { FileName = "shutdown.exe", Arguments = "/a", UseShellExecute = false, CreateNoWindow = true });
            status.Text = "Contador de reinicialização cancelado, se ainda estava ativo.";
            AppendLine("Comando de cancelamento enviado ao Windows.");
            restartPending = false;
            cancelButton.Enabled = false;
            cancelButton.Text = "Cancelar tarefa";
        }
        catch (Exception ex) { AppendLine("Não foi possível cancelar: " + ex.Message); }
    }

    private void OnFormClosing(object sender, FormClosingEventArgs e)
    {
        if (currentProcess != null && !currentProcess.HasExited)
        {
            DialogResult answer = MessageBox.Show("Há uma tarefa em andamento. Fechar o Prumo também vai interrompê-la.", "Fechar Prumo", MessageBoxButtons.YesNo, MessageBoxIcon.Warning);
            if (answer != DialogResult.Yes) { e.Cancel = true; return; }
            try { currentProcess.Kill(); } catch { }
        }
    }
}

internal static class Program
{
    [STAThread]
    private static void Main()
    {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new PrumoForm());
    }
}
