import java.time.LocalDate;
import java.util.Arrays;
import java.util.List;

public class Main {

    public static void main(String[] args) {

        // Creating Student
        Student student = new Student(
            "Rahul",
            "rahul@gmail.com",
            "BCA",
            Arrays.asList("Java", "Python", "SQL", "HTML")
        );

        // Creating Internship 1
        Internship internship1 = new Internship(
            "Java Developer Intern",
            "ABC Technologies",
            "Bangalore",
            "Hybrid",
            "3 Months",
            Arrays.asList("Java", "SQL", "Spring"),
            LocalDate.of(2026, 12, 15),
            "Work on Java application development.",
            "https://example.com/java"
        );

        // Creating Internship 2
        Internship internship2 = new Internship(
            "Python Developer Intern",
            "XYZ Solutions",
            "Remote",
            "Remote",
            "2 Months",
            Arrays.asList("Python", "SQL", "Machine Learning"),
            LocalDate.of(2026, 12, 20),
            "Work on Python-based projects.",
            "https://example.com/python"
        );

        // Creating Internship 3
        Internship internship3 = new Internship(
            "Web Developer Intern",
            "Tech World",
            "Mysore",
            "On-site",
            "4 Months",
            Arrays.asList("HTML", "CSS", "JavaScript"),
            LocalDate.of(2026, 12, 25),
            "Develop and maintain websites.",
            "https://example.com/web"
        );

        // Storing internships in a list
        List<Internship> internships = Arrays.asList(
            internship1,
            internship2,
            internship3
        );

        // Displaying student details
        System.out.println("===== STUDENT DETAILS =====");
        System.out.println("Name: " + student.getName());
        System.out.println("Email: " + student.getEmail());
        System.out.println("Branch: " + student.getBranch());
        System.out.println("Skills: " + student.getSkills());

        // Displaying ranked internships
        RankingEngine.displayRankings(student, internships);
    }
}
