import java.awt.*;
import java.net.URI;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import javax.swing.*;
import javax.swing.border.EmptyBorder;

public class InternshipGUI extends JFrame {

    private JTextField nameField;
    private JTextField emailField;
    private JTextField branchField;
    private JTextField skillsField;
    private JTextField filterField;
    private JLabel welcomeLabel;
    private JLabel totalInternshipsLabel;
    private JLabel bestMatchLabel;
    private JComboBox<String> modeFilter;

    private List<Internship> currentInternships;
    private Student currentStudent;

    private JPanel resultPanel;

    // Purple theme colors
    private final Color PURPLE = new Color(105, 65, 180);
    private final Color DARK_PURPLE = new Color(75, 40, 135);
    private final Color LIGHT_BG = new Color(245, 241, 252);
    private final Color WHITE = Color.WHITE;

    public InternshipGUI() {

        setTitle("Internship Searchs and Ranking System");
        setSize(900, 750);
        setDefaultCloseOperation(JFrame.EXIT_ON_CLOSE);
        setLocationRelativeTo(null);
        setLayout(new BorderLayout());

        // Main background
        JPanel mainPanel = new JPanel(new BorderLayout(20, 20));
        mainPanel.setBackground(LIGHT_BG);
        mainPanel.setBorder(new EmptyBorder(20, 25, 20, 25));

        // Header
        JPanel header = new JPanel(new BorderLayout());
        header.setBackground(PURPLE);
        header.setBorder(new EmptyBorder(25, 20, 25, 20));

        JLabel heading = new JLabel(
            "Internship Searchs & Ranking System",
            SwingConstants.CENTER
        );

        heading.setForeground(WHITE);
        heading.setFont(new Font("Arial", Font.BOLD, 25));

        JLabel subtitle = new JLabel(
            "Find the right internship based on your skills",
            SwingConstants.CENTER
        );

        subtitle.setForeground(WHITE);
        subtitle.setFont(new Font("Arial", Font.PLAIN, 14));

        header.add(heading, BorderLayout.CENTER);
        header.add(subtitle, BorderLayout.SOUTH);

        mainPanel.add(header, BorderLayout.NORTH);

        // Main content
        JPanel content = new JPanel();
        content.setLayout(new BoxLayout(content, BoxLayout.Y_AXIS));
        content.setBackground(LIGHT_BG);

        // Student form card
        JPanel formCard = new JPanel(new BorderLayout(10, 15));
        formCard.setBackground(WHITE);
        formCard.setBorder(new EmptyBorder(20, 25, 20, 25));
        formCard.setMaximumSize(new Dimension(Integer.MAX_VALUE, 270));

        JLabel formTitle = new JLabel("Student Details");
        formTitle.setFont(new Font("Arial", Font.BOLD, 19));
        formTitle.setForeground(DARK_PURPLE);

        JPanel form = new JPanel(new GridLayout(4, 2, 15, 15));
        form.setBackground(WHITE);

        nameField = new JTextField();
        emailField = new JTextField();
        branchField = new JTextField();
        skillsField = new JTextField();

        addFormRow(form, "Student Name:", nameField);
        addFormRow(form, "Email:", emailField);
        addFormRow(form, "Branch:", branchField);
        addFormRow(form, "Skills (comma separated):", skillsField);

        JButton searchButton = new JButton("Search Internships");

        searchButton.setBackground(PURPLE);
        searchButton.setForeground(WHITE);
        searchButton.setFont(new Font("Arial", Font.BOLD, 15));
        searchButton.setFocusPainted(false);
        searchButton.setBorder(new EmptyBorder(12, 20, 12, 20));
        searchButton.setCursor(new Cursor(Cursor.HAND_CURSOR));

        JPanel buttonPanel = new JPanel();
        buttonPanel.setBackground(WHITE);
        buttonPanel.add(searchButton);

        JPanel formContent = new JPanel(new BorderLayout(10, 15));
        formContent.setBackground(WHITE);
        formContent.add(formTitle, BorderLayout.NORTH);
        formContent.add(form, BorderLayout.CENTER);
        formContent.add(buttonPanel, BorderLayout.SOUTH);

        formCard.add(formContent, BorderLayout.CENTER);

        content.add(formCard);

content.add(Box.createVerticalStrut(15));

// Dashboard panel
JPanel dashboard = new JPanel(new GridLayout(1, 3, 15, 10));
dashboard.setBackground(WHITE);
dashboard.setBorder(new EmptyBorder(15, 15, 15, 15));
dashboard.setMaximumSize(
    new Dimension(Integer.MAX_VALUE, 100)
);

welcomeLabel = new JLabel("Welcome, Student!");
totalInternshipsLabel = new JLabel("Internships: 0");
bestMatchLabel = new JLabel("Best Match: 0%");

for (JLabel label : new JLabel[]{
        welcomeLabel,
        totalInternshipsLabel,
        bestMatchLabel
}) {
    label.setFont(new Font("Arial", Font.BOLD, 14));
    label.setForeground(DARK_PURPLE);
    dashboard.add(label);
}

content.add(dashboard);

        content.add(Box.createVerticalStrut(20));

        // Results heading
        JLabel resultsTitle = new JLabel("Recommended Internships");
        resultsTitle.setFont(new Font("Arial", Font.BOLD, 20));
        resultsTitle.setForeground(DARK_PURPLE);
        resultsTitle.setAlignmentX(Component.LEFT_ALIGNMENT);

        content.add(resultsTitle);

// Internship filter panel
JPanel filterPanel = new JPanel(new BorderLayout(10, 10));
filterPanel.setBackground(WHITE);
filterPanel.setBorder(new EmptyBorder(10, 10, 10, 10));

filterField = new JTextField();
filterField.setFont(new Font("Arial", Font.PLAIN, 14));
filterField.setBorder(BorderFactory.createTitledBorder(
    "Search by title, company or location"
));

modeFilter = new JComboBox<>(new String[]{
    "All Modes", "Remote", "Hybrid", "On-site"
});

JButton filterButton = new JButton("Filter");

filterButton.setBackground(PURPLE);
filterButton.setForeground(WHITE);

filterPanel.add(filterField, BorderLayout.CENTER);
filterPanel.add(modeFilter, BorderLayout.EAST);

filterButton.addActionListener(e -> applyFilters());

JPanel filterContainer = new JPanel(new BorderLayout(5, 5));
filterContainer.setBackground(LIGHT_BG);
filterContainer.add(filterPanel, BorderLayout.CENTER);
filterContainer.add(filterButton, BorderLayout.SOUTH);

content.add(filterContainer);
content.add(Box.createVerticalStrut(10));

        content.add(Box.createVerticalStrut(12));

        // Results panel
        resultPanel = new JPanel();
        resultPanel.setLayout(new BoxLayout(resultPanel, BoxLayout.Y_AXIS));
        resultPanel.setBackground(LIGHT_BG);

        JLabel message = new JLabel(
            "Enter your details and click Search Internships."
        );

        message.setFont(new Font("Arial", Font.PLAIN, 14));
        message.setForeground(Color.GRAY);

        resultPanel.add(message);

        JScrollPane scrollPane = new JScrollPane(resultPanel);
        scrollPane.setBorder(BorderFactory.createEmptyBorder());
        scrollPane.getViewport().setBackground(LIGHT_BG);
        scrollPane.setAlignmentX(Component.LEFT_ALIGNMENT);

        content.add(scrollPane);

        mainPanel.add(content, BorderLayout.CENTER);

        add(mainPanel);

        // Button action
        searchButton.addActionListener(e -> searchInternships());
    }

    // Adding labels and text fields
    private void addFormRow(JPanel panel, String label, JTextField field) {

        JLabel jLabel = new JLabel(label);
        jLabel.setFont(new Font("Arial", Font.BOLD, 13));

        field.setFont(new Font("Arial", Font.PLAIN, 14));
        field.setBorder(BorderFactory.createCompoundBorder(
            BorderFactory.createLineBorder(new Color(210, 200, 225)),
            new EmptyBorder(7, 8, 7, 8)
        ));

        panel.add(jLabel);
        panel.add(field);
    }

    // Search internships
    private void searchInternships() {

        String name = nameField.getText().trim();
        String email = emailField.getText().trim();
        String branch = branchField.getText().trim();
        String skillsInput = skillsField.getText().trim();

        if (name.isEmpty() || email.isEmpty()
                || branch.isEmpty() || skillsInput.isEmpty()) {

            JOptionPane.showMessageDialog(
                this,
                "Please fill all the fields!",
                "Input Error",
                JOptionPane.ERROR_MESSAGE
            );

            return;
        }

// Validate student name
if (!name.matches("[\\p{L}][\\p{L} .'-]*")) {

    JOptionPane.showMessageDialog(
        this,
        "Name should contain only letters and valid spaces or punctuation!",
        "Invalid Name",
        JOptionPane.ERROR_MESSAGE
    );

    return;
}


        
// Validate email
if (!email.matches("^[\\w.+-]+@[\\w.-]+\\.[A-Za-z]{2,}$")) {

    JOptionPane.showMessageDialog(
        this,
        "Please enter a valid email address!",
        "Invalid Email",
        JOptionPane.ERROR_MESSAGE
    );

    return;
}

// Validate branch
if (!branch.matches("[\\p{L}\\p{N} .&()/-]+")) {

    JOptionPane.showMessageDialog(
        this,
        "Please enter a valid branch!",
        "Invalid Branch",
        JOptionPane.ERROR_MESSAGE
    );

    return;
}

// Validate skills
if (skillsInput.matches(".*[^\\p{L}\\p{N} ,+#./-].*")
        || skillsInput.matches(".*,,.*")
        || skillsInput.startsWith(",")
        || skillsInput.endsWith(",")) {

    JOptionPane.showMessageDialog(
        this,
        "Please enter valid skills separated by commas!",
        "Invalid Skills",
        JOptionPane.ERROR_MESSAGE
    );

    return;
}


        List<String> skills = Arrays.asList(
            skillsInput.split("\\s*,\\s*")
        );

       currentStudent = new Student(name, email, branch, skills);

       currentInternships = Arrays.asList(
            new Internship(
                "Java Developer Intern",
                "ABC Technologies",
                "Bangalore",
                "Hybrid",
                "3 Months",
                Arrays.asList("Java", "SQL", "Spring"),
                LocalDate.of(2026, 12, 15),
                "Work on Java application development.",
                "https://example.com/java"
            ),

            new Internship(
                "Python Developer Intern",
                "XYZ Solutions",
                "Remote",
                "Remote",
                "2 Months",
                Arrays.asList("Python", "SQL", "Machine Learning"),
                LocalDate.of(2026, 12, 20),
                "Work on Python-based projects.",
                "https://example.com/python"
            ),

            new Internship(
                "Web Developer Intern",
                "Tech World",
                "Mysore",
                "On-site",
                "4 Months",
                Arrays.asList("HTML", "CSS", "JavaScript"),
                LocalDate.of(2026, 12, 25),
                "Develop and maintain websites.",
                "https://example.com/web"
            )
        );

       applyFilters();
    }

    // Display internship cards
    private void displayResults(
            Student student, List<Internship> ranked) {

        resultPanel.removeAll();

        for (int i = 0; i < ranked.size(); i++) {

            Internship internship = ranked.get(i);

            double score =
                RankingEngine.calculateMatch(student, internship);

            JPanel card = new JPanel(new BorderLayout(10, 10));
            card.setBackground(WHITE);
            card.setBorder(BorderFactory.createCompoundBorder(
                BorderFactory.createLineBorder(
                    new Color(220, 210, 235)
                ),
                new EmptyBorder(15, 20, 15, 20)
            ));

            card.setMaximumSize(
                new Dimension(Integer.MAX_VALUE, 210)
            );

            JLabel title = new JLabel(
                (i + 1) + ". " + internship.getTitle()
            );

            title.setFont(new Font("Arial", Font.BOLD, 17));
            title.setForeground(DARK_PURPLE);

            JLabel organization = new JLabel(
                "Organization: " + internship.getOrganization()
            );

            JLabel location = new JLabel(
                "Location: " + internship.getLocation()
                + " | Work Mode: " + internship.getWorkMode()
            );

            JLabel duration = new JLabel(
                "Duration: " + internship.getDuration()
            );

            JLabel requiredSkills = new JLabel(
                "Required Skills: " + internship.getRequiredSkills()
            );

            JLabel deadline = new JLabel(
                "Application Deadline: " + internship.getDeadline()
            );

            JLabel match = new JLabel(
                String.format("Match: %.2f%%", score)
            );

            match.setFont(new Font("Arial", Font.BOLD, 15));
            match.setForeground(PURPLE);

            JPanel details = new JPanel();
            details.setLayout(new BoxLayout(details, BoxLayout.Y_AXIS));
            details.setBackground(WHITE);

            details.add(title);
            details.add(Box.createVerticalStrut(8));
            details.add(organization);
            details.add(location);
            details.add(duration);
            details.add(requiredSkills);
            details.add(deadline);

card.add(details, BorderLayout.CENTER);

// Bottom panel
JPanel bottomPanel = new JPanel(new BorderLayout());
bottomPanel.setBackground(WHITE);

bottomPanel.add(match, BorderLayout.WEST);

// Apply Now button
JButton applyButton = new JButton("Apply Now");

applyButton.setBackground(PURPLE);
applyButton.setForeground(WHITE);
applyButton.setFont(new Font("Arial", Font.BOLD, 13));
applyButton.setFocusPainted(false);
applyButton.setCursor(new Cursor(Cursor.HAND_CURSOR));

applyButton.addActionListener(e -> {

    try {
        Desktop.getDesktop().browse(
            new URI(internship.getApplicationLink())
        );

    } catch (Exception ex) {

        JOptionPane.showMessageDialog(
            this,
            "Unable to open application link!",
            "Error",
            JOptionPane.ERROR_MESSAGE
        );
    }
});

bottomPanel.add(applyButton, BorderLayout.EAST);

card.add(bottomPanel, BorderLayout.SOUTH);



            resultPanel.add(card);
            resultPanel.add(Box.createVerticalStrut(12));
        }

        resultPanel.revalidate();
        resultPanel.repaint();
    }

private void applyFilters() {

    if (currentInternships == null || currentStudent == null) {
        return;
    }

    String keyword = filterField.getText()
            .trim().toLowerCase();

    String selectedMode =
            (String) modeFilter.getSelectedItem();

    List<Internship> filtered = new ArrayList<>();

    for (Internship internship : currentInternships) {

        boolean matchesKeyword =
            internship.getTitle().toLowerCase().contains(keyword)
            || internship.getOrganization().toLowerCase().contains(keyword)
            || internship.getLocation().toLowerCase().contains(keyword);

        boolean matchesMode =
            selectedMode.equals("All Modes")
            || internship.getWorkMode().equalsIgnoreCase(selectedMode);

        if (matchesKeyword && matchesMode) {
            filtered.add(internship);
        }
    }

    if (filtered.isEmpty()) {

        resultPanel.removeAll();

        JLabel noResults = new JLabel(
            "No matching internships found!"
        );

        noResults.setFont(new Font("Arial", Font.BOLD, 15));
        noResults.setForeground(DARK_PURPLE);

        resultPanel.add(noResults);

        resultPanel.revalidate();
        resultPanel.repaint();
        totalInternshipsLabel.setText("Internships: 0");
        bestMatchLabel.setText("Best Match: 0%");

        return;
    }

    List<Internship> ranked =
        RankingEngine.rankInternships(currentStudent, filtered);

welcomeLabel.setText(
    "Welcome, " + currentStudent.getName() + "!"
);

totalInternshipsLabel.setText(
    "Internships: " + filtered.size()
);

double bestScore = RankingEngine.calculateMatch(
    currentStudent, ranked.get(0)
);

bestMatchLabel.setText(
    String.format("Best Match: %.2f%%", bestScore)
);


    displayResults(currentStudent, ranked);
}


    public static void main(String[] args) {

        SwingUtilities.invokeLater(() -> {
            InternshipGUI gui = new InternshipGUI();
            gui.setVisible(true);
        });
    }
}
