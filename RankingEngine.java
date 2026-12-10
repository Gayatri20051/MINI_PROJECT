
import java.util.ArrayList;
import java.util.List;

public class RankingEngine {

    public static double calculateMatch(Student student, Internship internship) {
        List<String> studentSkills = student.getSkills();
        List<String> requiredSkills = internship.getRequiredSkills();

        if (requiredSkills.isEmpty()) {
            return 0.0;
        }

        int matchedSkills = 0;

        for (String required : requiredSkills) {
            for (String skill : studentSkills) {
                if (required.equalsIgnoreCase(skill)) {
                    matchedSkills++;
                    break;
                }
            }
        }

        double percentage = (matchedSkills * 100.0) / requiredSkills.size();

        return percentage;
    }

    public static List<Internship> rankInternships(Student student, List<Internship> internships) {
        List<Internship> ranked = new ArrayList<>(internships);

        ranked.sort((a, b) ->
            Double.compare(
                calculateMatch(student, b),
                calculateMatch(student, a)
            )
        );

        return ranked;
    }

    public static void displayRankings(Student student, List<Internship> internships) {
        List<Internship> ranked = rankInternships(student, internships);

        System.out.println("\n===== INTERNSHIP RANKINGS =====");

        int rank = 1;

        for (Internship internship : ranked) {
            double score = calculateMatch(student, internship);

            System.out.println("\nRank " + rank);
            System.out.println(internship);
            System.out.printf("Match Percentage: %.2f%%\n", score);

            rank++;
        }
    }
}
